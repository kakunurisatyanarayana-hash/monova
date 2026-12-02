using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Npgsql;

namespace MonovaServer;

/// One change sent by a phone. [BaseVersion] is the version of the record the phone last saw (0 for a new record).
/// [Data] holds the fields; for an "edit" it holds the reason and before/after text.
public sealed record SyncEvent(Guid EventId, string Entity, Guid Id, long BaseVersion, bool Deleted, JsonElement Data);

public sealed class ValidationException(string message) : Exception(message);

/// A change that conflicts with a newer server version. Its transaction is rolled back, so the event is not
/// marked as applied and can be sent again after the owner chooses which version to keep.
public sealed class ConflictException(object payload) : Exception("conflict")
{
    public object Payload { get; } = payload;
}

/// Applies phone changes to the server database, and sends changes back to phones that ask for them.
/// Rules (see server/db/001_init.sql):
///  - a repeated event id is ignored, so a retry after a lost reply is safe;
///  - a change is applied only when the phone saw the latest version; otherwise it is reported as a conflict;
///  - a change the server cannot accept (missing customer, bad amount) is rejected and not applied;
///  - history (edits) is only added, never changed.
public sealed class SyncService(Db db)
{
    public const int MaxBatch = 200;
    private const int MaxPull = 500;

    private static readonly HashSet<string> VersionedEntities = ["customer", "bill", "payment"];

    public async Task<List<object>> PushAsync(string owner, IReadOnlyList<SyncEvent> events)
    {
        var results = new List<object>(events.Count);
        foreach (var e in events)
        {
            try
            {
                await using var conn = await db.Source.OpenConnectionAsync();
                await using var tx = await conn.BeginTransactionAsync();
                var result = await ApplyAsync(conn, tx, owner, e);
                await tx.CommitAsync();
                results.Add(result);
            }
            catch (ConflictException ex)
            {
                results.Add(ex.Payload);
            }
            catch (ValidationException ex)
            {
                results.Add(new { eventId = e.EventId, status = "rejected", message = ex.Message });
            }
            catch (PostgresException ex) when (ex.SqlState is "23503" or "23514" or "23502" or "22001" or "22003" or "22007" or "22008")
            {
                results.Add(new { eventId = e.EventId, status = "rejected", message = RejectMessage(ex) });
            }
        }
        return results;
    }

    public async Task<object> PullAsync(string owner, long after, int limit)
    {
        limit = Math.Clamp(limit, 1, MaxPull);
        var changes = new List<object>();
        long last = after;

        await using var conn = await db.Source.OpenConnectionAsync();
        var rows = new List<(long Seq, string Entity, Guid Id, long Version)>();
        await using (var cmd = new NpgsqlCommand(
            "SELECT seq, entity, entity_id, version FROM change_log WHERE owner_id = @o AND seq > @a ORDER BY seq LIMIT @l", conn))
        {
            cmd.Parameters.AddWithValue("o", owner);
            cmd.Parameters.AddWithValue("a", after);
            cmd.Parameters.AddWithValue("l", limit);
            await using var r = await cmd.ExecuteReaderAsync();
            while (await r.ReadAsync()) rows.Add((r.GetInt64(0), r.GetString(1), r.GetGuid(2), r.GetInt64(3)));
        }

        foreach (var row in rows)
        {
            var record = await LoadAsync(conn, owner, row.Entity, row.Id);
            if (record is not null) changes.Add(new { seq = row.Seq, entity = row.Entity, id = row.Id, version = row.Version, record.Value.deleted, record.Value.data });
            last = row.Seq;
        }
        return new { changes, cursor = last };
    }

    private async Task<object> ApplyAsync(NpgsqlConnection conn, NpgsqlTransaction tx, string owner, SyncEvent e)
    {
        if (e.Entity is not ("customer" or "bill" or "payment" or "edit" or "farm"))
            throw new ValidationException($"Unknown entity '{e.Entity}'.");

        // Mark the event as seen. A second copy of the same event finds it here and changes nothing.
        await using (var seen = new NpgsqlCommand(
            "INSERT INTO applied_events (owner_id, event_id) VALUES (@o, @e) ON CONFLICT DO NOTHING", conn, tx))
        {
            seen.Parameters.AddWithValue("o", owner);
            seen.Parameters.AddWithValue("e", e.EventId);
            if (await seen.ExecuteNonQueryAsync() == 0)
                return new { eventId = e.EventId, status = "duplicate" };
        }

        if (e.Entity == "edit") return await ApplyEditAsync(conn, tx, owner, e);

        // Farm records get their id from the owner and the record key, so every phone maps the same record to the same row.
        var farmKey = e.Entity == "farm" ? FarmKeyOf(e) : null;
        var id = farmKey is null ? e.Id : FarmRecordId(owner, farmKey);
        var table = e.Entity switch { "customer" => "customers", "bill" => "bills", "farm" => "farm_records", _ => "payments" };
        var (exists, serverVersion) = await CurrentVersionAsync(conn, tx, table, owner, id);
        if ((!exists && e.BaseVersion != 0) || (exists && serverVersion != e.BaseVersion))
        {
            throw new ConflictException(new { eventId = e.EventId, status = "conflict", serverVersion, message = "The record changed on another device. Choose which version to keep." });
        }
        var newVersion = exists ? serverVersion + 1 : 1;

        switch (e.Entity)
        {
            case "customer": await WriteCustomerAsync(conn, tx, owner, e, newVersion); break;
            case "bill": await WriteBillAsync(conn, tx, owner, e, newVersion); break;
            case "payment": await WritePaymentAsync(conn, tx, owner, e, newVersion); break;
            case "farm": await WriteFarmAsync(conn, tx, owner, id, e, newVersion); break;
        }
        await LogChangeAsync(conn, tx, owner, e.Entity, id, newVersion);
        return new { eventId = e.EventId, status = "applied", version = newVersion };
    }

    private static async Task<(bool exists, long version)> CurrentVersionAsync(NpgsqlConnection conn, NpgsqlTransaction tx, string table, string owner, Guid id)
    {
        // "table" comes only from the fixed names above, never from the phone.
        await using var cmd = new NpgsqlCommand($"SELECT version FROM {table} WHERE owner_id = @o AND id = @i FOR UPDATE", conn, tx);
        cmd.Parameters.AddWithValue("o", owner);
        cmd.Parameters.AddWithValue("i", id);
        var v = await cmd.ExecuteScalarAsync();
        return v is null ? (false, 0) : (true, (long)v);
    }

    private static async Task WriteCustomerAsync(NpgsqlConnection conn, NpgsqlTransaction tx, string owner, SyncEvent e, long version)
    {
        var d = e.Data;
        var name = Str(d, "name").Trim();
        if (name.Length == 0) throw new ValidationException("A customer needs a name.");
        await using var cmd = new NpgsqlCommand(@"
            INSERT INTO customers (owner_id, id, name, phone, annual_rate_percent, interest_method, credit_months, credit_days,
                                   party_type, i_owe, compound, note_base64, note_caption, version, deleted, updated_at)
            VALUES (@o, @i, @name, @phone, @rate, @method, @months, @days, @party, @iowe, @compound, @nb, @nc, @v, @del, now())
            ON CONFLICT (owner_id, id) DO UPDATE SET
              name = EXCLUDED.name, phone = EXCLUDED.phone, annual_rate_percent = EXCLUDED.annual_rate_percent,
              interest_method = EXCLUDED.interest_method, credit_months = EXCLUDED.credit_months, credit_days = EXCLUDED.credit_days,
              party_type = EXCLUDED.party_type, i_owe = EXCLUDED.i_owe, compound = EXCLUDED.compound,
              note_base64 = EXCLUDED.note_base64, note_caption = EXCLUDED.note_caption,
              version = EXCLUDED.version, deleted = EXCLUDED.deleted, updated_at = now()", conn, tx);
        cmd.Parameters.AddWithValue("o", owner);
        cmd.Parameters.AddWithValue("i", e.Id);
        cmd.Parameters.AddWithValue("name", name);
        cmd.Parameters.AddWithValue("phone", Str(d, "phone"));
        cmd.Parameters.AddWithValue("rate", Dbl(d, "annualRatePercent"));
        cmd.Parameters.AddWithValue("method", Str(d, "interestMethod", "perBill"));
        cmd.Parameters.AddWithValue("months", (int)Long(d, "creditMonths", 1));
        cmd.Parameters.AddWithValue("days", (int)Long(d, "creditDays", 0));
        cmd.Parameters.AddWithValue("party", Str(d, "partyType", "customer"));
        cmd.Parameters.AddWithValue("iowe", Bool(d, "iOwe"));
        cmd.Parameters.AddWithValue("compound", Bool(d, "compound"));
        cmd.Parameters.AddWithValue("nb", Str(d, "noteBase64"));
        cmd.Parameters.AddWithValue("nc", Str(d, "noteCaption"));
        cmd.Parameters.AddWithValue("v", version);
        cmd.Parameters.AddWithValue("del", e.Deleted);
        await cmd.ExecuteNonQueryAsync();
    }

    private static async Task WriteBillAsync(NpgsqlConnection conn, NpgsqlTransaction tx, string owner, SyncEvent e, long version)
    {
        var d = e.Data;
        var customerId = GuidReq(d, "customerId");
        await using var cmd = new NpgsqlCommand(@"
            INSERT INTO bills (owner_id, id, customer_id, bill_date, biller_name, description, amount_paise, final_paise, notes, version, deleted, updated_at)
            VALUES (@o, @i, @c, @date, @biller, @desc, @amount, @final, @notes, @v, @del, now())
            ON CONFLICT (owner_id, id) DO UPDATE SET
              customer_id = EXCLUDED.customer_id, bill_date = EXCLUDED.bill_date, biller_name = EXCLUDED.biller_name,
              description = EXCLUDED.description, amount_paise = EXCLUDED.amount_paise, final_paise = EXCLUDED.final_paise,
              notes = EXCLUDED.notes, version = EXCLUDED.version, deleted = EXCLUDED.deleted, updated_at = now()", conn, tx);
        cmd.Parameters.AddWithValue("o", owner);
        cmd.Parameters.AddWithValue("i", e.Id);
        cmd.Parameters.AddWithValue("c", customerId);
        cmd.Parameters.AddWithValue("date", DateReq(d, "date"));
        cmd.Parameters.AddWithValue("biller", Str(d, "billerName"));
        cmd.Parameters.AddWithValue("desc", Str(d, "description"));
        cmd.Parameters.AddWithValue("amount", Long(d, "amountPaise"));
        cmd.Parameters.AddWithValue("final", Long(d, "finalPaise"));
        cmd.Parameters.AddWithValue("notes", Str(d, "notes"));
        cmd.Parameters.AddWithValue("v", version);
        cmd.Parameters.AddWithValue("del", e.Deleted);
        await cmd.ExecuteNonQueryAsync();
    }

    private static async Task WritePaymentAsync(NpgsqlConnection conn, NpgsqlTransaction tx, string owner, SyncEvent e, long version)
    {
        var d = e.Data;
        var customerId = GuidReq(d, "customerId");
        var billId = GuidOpt(d, "billId");
        await using var cmd = new NpgsqlCommand(@"
            INSERT INTO payments (owner_id, id, customer_id, bill_id, pay_date, paise, note, version, deleted, updated_at)
            VALUES (@o, @i, @c, @bill, @date, @paise, @note, @v, @del, now())
            ON CONFLICT (owner_id, id) DO UPDATE SET
              customer_id = EXCLUDED.customer_id, bill_id = EXCLUDED.bill_id, pay_date = EXCLUDED.pay_date,
              paise = EXCLUDED.paise, note = EXCLUDED.note, version = EXCLUDED.version, deleted = EXCLUDED.deleted, updated_at = now()", conn, tx);
        cmd.Parameters.AddWithValue("o", owner);
        cmd.Parameters.AddWithValue("i", e.Id);
        cmd.Parameters.AddWithValue("c", customerId);
        cmd.Parameters.AddWithValue("bill", (object?)billId ?? DBNull.Value);
        cmd.Parameters.AddWithValue("date", DateReq(d, "date"));
        cmd.Parameters.AddWithValue("paise", Long(d, "paise"));
        cmd.Parameters.AddWithValue("note", Str(d, "note"));
        cmd.Parameters.AddWithValue("v", version);
        cmd.Parameters.AddWithValue("del", e.Deleted);
        await cmd.ExecuteNonQueryAsync();
    }

    private static async Task<object> ApplyEditAsync(NpgsqlConnection conn, NpgsqlTransaction tx, string owner, SyncEvent e)
    {
        var d = e.Data;
        var kind = Str(d, "targetKind");
        if (kind is not ("bill" or "payment")) throw new ValidationException("An edit must be for a bill or a payment.");
        var reason = Str(d, "reason").Trim();
        if (reason.Length < 8) throw new ValidationException("The reason for a change needs at least 8 letters.");
        var at = DateTimeOffset.TryParse(Str(d, "at"), CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal, out var parsed)
            ? parsed
            : throw new ValidationException("The edit needs a valid time.");

        // History is only ever added. An edit that is already here is not changed.
        await using var cmd = new NpgsqlCommand(@"
            INSERT INTO bill_edits (owner_id, id, target_kind, target_id, at, reason, before_text, after_text)
            VALUES (@o, @i, @kind, @target, @at, @reason, @before, @after)
            ON CONFLICT (owner_id, id) DO NOTHING", conn, tx);
        cmd.Parameters.AddWithValue("o", owner);
        cmd.Parameters.AddWithValue("i", e.Id);
        cmd.Parameters.AddWithValue("kind", kind);
        cmd.Parameters.AddWithValue("target", GuidReq(d, "targetId"));
        cmd.Parameters.AddWithValue("at", at);
        cmd.Parameters.AddWithValue("reason", reason);
        cmd.Parameters.AddWithValue("before", Str(d, "before"));
        cmd.Parameters.AddWithValue("after", Str(d, "after"));
        if (await cmd.ExecuteNonQueryAsync() == 0) return new { eventId = e.EventId, status = "duplicate" };

        await LogChangeAsync(conn, tx, owner, "edit", e.Id, 1);
        return new { eventId = e.EventId, status = "applied", version = 1L };
    }

    private static async Task LogChangeAsync(NpgsqlConnection conn, NpgsqlTransaction tx, string owner, string entity, Guid id, long version)
    {
        await using var cmd = new NpgsqlCommand(
            "INSERT INTO change_log (owner_id, entity, entity_id, version) VALUES (@o, @e, @i, @v)", conn, tx);
        cmd.Parameters.AddWithValue("o", owner);
        cmd.Parameters.AddWithValue("e", entity);
        cmd.Parameters.AddWithValue("i", id);
        cmd.Parameters.AddWithValue("v", version);
        await cmd.ExecuteNonQueryAsync();
    }

    /// Reads one record in the same shape the phone sends it. Null when it does not exist.
    private static async Task<(bool deleted, object data)?> LoadAsync(NpgsqlConnection conn, string owner, string entity, Guid id)
    {
        string sql = entity switch
        {
            "customer" => "SELECT name, phone, annual_rate_percent, interest_method, credit_months, credit_days, party_type, i_owe, compound, note_base64, note_caption, deleted FROM customers WHERE owner_id=@o AND id=@i",
            "bill" => "SELECT customer_id, bill_date, biller_name, description, amount_paise, final_paise, notes, deleted FROM bills WHERE owner_id=@o AND id=@i",
            "payment" => "SELECT customer_id, bill_id, pay_date, paise, note, deleted FROM payments WHERE owner_id=@o AND id=@i",
            "farm" => "SELECT data::text, deleted FROM farm_records WHERE owner_id=@o AND id=@i",
            _ => "SELECT target_kind, target_id, at, reason, before_text, after_text FROM bill_edits WHERE owner_id=@o AND id=@i",
        };
        await using var cmd = new NpgsqlCommand(sql, conn);
        cmd.Parameters.AddWithValue("o", owner);
        cmd.Parameters.AddWithValue("i", id);
        await using var r = await cmd.ExecuteReaderAsync();
        if (!await r.ReadAsync()) return null;

        switch (entity)
        {
            case "customer":
                return (r.GetBoolean(11), new
                {
                    name = r.GetString(0), phone = r.GetString(1), annualRatePercent = (double)r.GetDecimal(2),
                    interestMethod = r.GetString(3), creditMonths = r.GetInt32(4), creditDays = r.GetInt32(5),
                    partyType = r.GetString(6), iOwe = r.GetBoolean(7), compound = r.GetBoolean(8),
                    noteBase64 = r.GetString(9), noteCaption = r.GetString(10),
                });
            case "bill":
                return (r.GetBoolean(7), new
                {
                    customerId = r.GetGuid(0), date = r.GetFieldValue<DateOnly>(1).ToString("yyyy-MM-dd"),
                    billerName = r.GetString(2), description = r.GetString(3), amountPaise = r.GetInt64(4),
                    finalPaise = r.GetInt64(5), notes = r.GetString(6),
                });
            case "payment":
                return (r.GetBoolean(5), new
                {
                    customerId = r.GetGuid(0), billId = r.IsDBNull(1) ? null : (Guid?)r.GetGuid(1),
                    date = r.GetFieldValue<DateOnly>(2).ToString("yyyy-MM-dd"), paise = r.GetInt64(3), note = r.GetString(4),
                });
            case "farm":
                return (r.GetBoolean(1), JsonSerializer.Deserialize<JsonElement>(r.GetString(0)));
            default:
                return (false, new
                {
                    targetKind = r.GetString(0), targetId = r.GetGuid(1),
                    at = r.GetFieldValue<DateTimeOffset>(2).ToString("o"), reason = r.GetString(3),
                    before = r.GetString(4), after = r.GetString(5),
                });
        }
    }

    // ---- farm records ----

    private static readonly HashSet<string> FarmKinds = ["customer", "field", "period", "employee", "group", "labour_job", "bin"];

    private const int MaxFarmRecordChars = 2_000_000;

    /// The phone's key for a farm record, "kind:id". Checked here so a bad key is never stored.
    private static string FarmKeyOf(SyncEvent e)
    {
        var kind = Str(e.Data, "kind");
        var key = Str(e.Data, "key");
        if (!FarmKinds.Contains(kind)) throw new ValidationException("Unknown farm record kind.");
        if (key.Length == 0 || key.Length > 200 || !key.StartsWith(kind + ":", StringComparison.Ordinal))
            throw new ValidationException("A farm record needs a key like 'customer:123'.");
        return key;
    }

    /// The same farm record gets the same id on every phone: a hash of the owner and the key.
    private static Guid FarmRecordId(string owner, string key) =>
        new(MD5.HashData(Encoding.UTF8.GetBytes(owner + "\u001f" + key)));

    private static async Task WriteFarmAsync(NpgsqlConnection conn, NpgsqlTransaction tx, string owner, Guid id, SyncEvent e, long version)
    {
        var json = e.Data.GetRawText();
        if (json.Length > MaxFarmRecordChars) throw new ValidationException("This farm record is too large to save.");
        await using var cmd = new NpgsqlCommand(
            @"INSERT INTO farm_records (owner_id, id, record_key, version, deleted, data, updated_at)
              VALUES (@o, @i, @k, @v, @d, @j::jsonb, now())
              ON CONFLICT (owner_id, id) DO UPDATE SET version = @v, deleted = @d, data = @j::jsonb, updated_at = now()", conn, tx);
        cmd.Parameters.AddWithValue("o", owner);
        cmd.Parameters.AddWithValue("i", id);
        cmd.Parameters.AddWithValue("k", FarmKeyOf(e));
        cmd.Parameters.AddWithValue("v", version);
        cmd.Parameters.AddWithValue("d", e.Deleted);
        cmd.Parameters.AddWithValue("j", json);
        await cmd.ExecuteNonQueryAsync();
    }

    // ---- reading the phone's data safely ----

    private static string Str(JsonElement d, string name, string fallback = "") =>
        d.ValueKind == JsonValueKind.Object && d.TryGetProperty(name, out var p) && p.ValueKind == JsonValueKind.String ? p.GetString()! : fallback;

    private static long Long(JsonElement d, string name, long fallback = 0)
    {
        if (d.ValueKind != JsonValueKind.Object || !d.TryGetProperty(name, out var p)) return fallback;
        if (p.ValueKind != JsonValueKind.Number || !p.TryGetInt64(out var v)) throw new ValidationException($"'{name}' must be a whole number.");
        return v;
    }

    private static double Dbl(JsonElement d, string name)
    {
        if (d.ValueKind != JsonValueKind.Object || !d.TryGetProperty(name, out var p)) return 0;
        if (p.ValueKind != JsonValueKind.Number || !p.TryGetDouble(out var v)) throw new ValidationException($"'{name}' must be a number.");
        return v;
    }

    private static bool Bool(JsonElement d, string name) =>
        d.ValueKind == JsonValueKind.Object && d.TryGetProperty(name, out var p) && p.ValueKind == JsonValueKind.True;

    private static Guid GuidReq(JsonElement d, string name) =>
        GuidOpt(d, name) ?? throw new ValidationException($"'{name}' is missing.");

    private static Guid? GuidOpt(JsonElement d, string name)
    {
        var s = Str(d, name);
        if (s.Length == 0) return null;
        return Guid.TryParse(s, out var g) ? g : throw new ValidationException($"'{name}' is not an id.");
    }

    private static DateOnly DateReq(JsonElement d, string name)
    {
        var s = Str(d, name);
        return DateOnly.TryParseExact(s, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var date)
            ? date
            : throw new ValidationException($"'{name}' must be a date like 2026-01-31.");
    }

    private static string RejectMessage(PostgresException ex) => ex.SqlState switch
    {
        "23503" => "The customer or bill for this record does not exist on the server.",
        "23514" => "A value is outside the allowed range (for example a negative amount).",
        "23502" => "A required field is missing.",
        _ => "A value is too long or in the wrong format.",
    };
}
