using System.Text.Json;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using MonovaServer;
using Npgsql;

var builder = WebApplication.CreateBuilder(args);
var config = builder.Configuration;

// The database connection comes from an environment variable (MONOVA_DB) or Db:ConnectionString. Never commit it.
var connectionString = config["Db:ConnectionString"] ?? Environment.GetEnvironmentVariable("MONOVA_DB")
    ?? throw new InvalidOperationException("Set MONOVA_DB to the PostgreSQL connection string.");

// Firebase project for sign-in (monova-7516a). Tokens from the app are checked against it.
var firebaseProject = config["Firebase:ProjectId"] ?? throw new InvalidOperationException("Set Firebase:ProjectId.");

// Development only: lets a local test send an owner id in a header instead of a Firebase token.
var allowDevOwnerHeader = builder.Environment.IsDevelopment() && config.GetValue<bool>("Dev:AllowOwnerHeader");

var db = new Db(connectionString);
await db.MigrateAsync();
builder.Services.AddSingleton(db);
builder.Services.AddSingleton<SyncService>();

builder.Services
    .AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(o =>
    {
        o.Authority = $"https://securetoken.google.com/{firebaseProject}";
        o.TokenValidationParameters.ValidIssuer = $"https://securetoken.google.com/{firebaseProject}";
        o.TokenValidationParameters.ValidAudience = firebaseProject;
    });

// Development only: the local web app (on this laptop) may call the local server from the browser.
// Only localhost origins are allowed, and only when the development owner header is enabled.
if (allowDevOwnerHeader)
{
    builder.Services.AddCors(o => o.AddPolicy("DevLocalWeb", p => p
        .WithOrigins("http://localhost:3041", "http://127.0.0.1:3041", "http://localhost:5000", "http://localhost:8080")
        .AllowAnyHeader()
        .AllowAnyMethod()));
}

var app = builder.Build();
if (allowDevOwnerHeader) app.UseCors("DevLocalWeb");
app.UseAuthentication();

// The owner of the data is the signed-in Firebase user. No token means no access.
string? OwnerOf(HttpContext ctx)
{
    if (ctx.User.Identity?.IsAuthenticated == true)
        return ctx.User.FindFirst("user_id")?.Value ?? ctx.User.FindFirst("sub")?.Value;
    if (allowDevOwnerHeader && ctx.Request.Headers.TryGetValue("X-Dev-Owner", out var dev) && !string.IsNullOrWhiteSpace(dev))
        return dev.ToString();
    return null;
}

app.MapGet("/health", async (Db d) =>
{
    await using var conn = await d.Source.OpenConnectionAsync();
    await using var cmd = new NpgsqlCommand("SELECT 1", conn);
    await cmd.ExecuteScalarAsync();
    return Results.Ok(new { status = "ok", database = "ok" });
});

app.MapGet("/v1/me", (HttpContext ctx) =>
{
    var owner = OwnerOf(ctx);
    return owner is null ? Results.Unauthorized() : Results.Ok(new { owner });
});

app.MapPost("/v1/sync/push", async (HttpContext ctx, JsonElement body, SyncService sync) =>
{
    var owner = OwnerOf(ctx);
    if (owner is null) return Results.Unauthorized();
    if (body.ValueKind != JsonValueKind.Object || !body.TryGetProperty("events", out var list) || list.ValueKind != JsonValueKind.Array)
        return Results.BadRequest(new { error = "Send a JSON object with an \"events\" list." });

    try
    {
        var events = new List<SyncEvent>();
        foreach (var item in list.EnumerateArray())
        {
            if (events.Count >= SyncService.MaxBatch)
                return Results.BadRequest(new { error = $"At most {SyncService.MaxBatch} events per request." });
            events.Add(ParseEvent(item));
        }
        return Results.Ok(new { results = await sync.PushAsync(owner, events) });
    }
    catch (ValidationException ex)
    {
        return Results.BadRequest(new { error = ex.Message });
    }
});

app.MapGet("/v1/sync/pull", async (HttpContext ctx, long? after, int? limit, SyncService sync) =>
{
    var owner = OwnerOf(ctx);
    if (owner is null) return Results.Unauthorized();
    return Results.Ok(await sync.PullAsync(owner, after ?? 0, limit ?? 200));
});

app.Run();

static SyncEvent ParseEvent(JsonElement item)
{
    if (item.ValueKind != JsonValueKind.Object) throw new ValidationException("Each event must be an object.");
    static string Text(JsonElement e, string name) =>
        e.TryGetProperty(name, out var p) && p.ValueKind == JsonValueKind.String ? p.GetString()! : throw new ValidationException($"Event field '{name}' is missing.");
    static Guid Id(JsonElement e, string name) =>
        Guid.TryParse(Text(e, name), out var g) ? g : throw new ValidationException($"Event field '{name}' is not an id.");

    var eventId = Id(item, "eventId");
    var entity = Text(item, "entity");
    var id = Id(item, "id");
    var baseVersion = item.TryGetProperty("baseVersion", out var bv) && bv.TryGetInt64(out var v) ? v : 0;
    var deleted = item.TryGetProperty("deleted", out var del) && del.ValueKind == JsonValueKind.True;
    var data = item.TryGetProperty("data", out var d) ? d.Clone() : JsonDocument.Parse("{}").RootElement.Clone();
    return new SyncEvent(eventId, entity, id, baseVersion, deleted, data);
}
