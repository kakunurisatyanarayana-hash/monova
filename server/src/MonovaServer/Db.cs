using System.Reflection;
using Npgsql;

namespace MonovaServer;

/// The database connection and the schema migrations. Migrations are the .sql files in server/db, embedded in the
/// program. Each runs once, in order, inside its own transaction, and is recorded in schema_migrations.
public sealed class Db
{
    public NpgsqlDataSource Source { get; }

    public Db(string connectionString)
    {
        Source = NpgsqlDataSource.Create(connectionString);
    }

    public async Task MigrateAsync(CancellationToken ct = default)
    {
        await using var conn = await Source.OpenConnectionAsync(ct);
        await using (var create = new NpgsqlCommand(
            "CREATE TABLE IF NOT EXISTS schema_migrations (name text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now())", conn))
        {
            await create.ExecuteNonQueryAsync(ct);
        }

        var asm = Assembly.GetExecutingAssembly();
        var scripts = asm.GetManifestResourceNames()
            .Where(n => n.EndsWith(".sql", StringComparison.OrdinalIgnoreCase))
            .OrderBy(n => n, StringComparer.Ordinal)
            .ToList();

        foreach (var name in scripts)
        {
            await using var check = new NpgsqlCommand("SELECT 1 FROM schema_migrations WHERE name = @n", conn);
            check.Parameters.AddWithValue("n", name);
            if (await check.ExecuteScalarAsync(ct) is not null) continue;

            string sql;
            using (var stream = asm.GetManifestResourceStream(name)!)
            using (var reader = new StreamReader(stream))
            {
                sql = await reader.ReadToEndAsync(ct);
            }

            await using var tx = await conn.BeginTransactionAsync(ct);
            await using (var run = new NpgsqlCommand(sql, conn, tx))
            {
                await run.ExecuteNonQueryAsync(ct);
            }
            await using (var record = new NpgsqlCommand("INSERT INTO schema_migrations (name) VALUES (@n)", conn, tx))
            {
                record.Parameters.AddWithValue("n", name);
                await record.ExecuteNonQueryAsync(ct);
            }
            await tx.CommitAsync(ct);
        }
    }
}
