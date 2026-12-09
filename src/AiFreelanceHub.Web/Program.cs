using AiFreelanceHub.Web.Hiring;
using AiFreelanceHub.Web.Authentication;
using AiFreelanceHub.Web.Data;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Identity;

var builder = WebApplication.CreateBuilder(args);

// Add services to the container.
builder.Services.AddRazorPages(options =>
{
    options.Conventions.AuthorizeFolder("/Workspace", "MarketplaceMember");
    options.Conventions.AuthorizeFolder("/Profile", "MarketplaceMember");
    options.Conventions.AuthorizeFolder("/Talent", "ClientOnly");
    options.Conventions.AuthorizePage("/Projects/Create", "ClientOnly");
    options.Conventions.AuthorizePage("/Projects/Mine", "ClientOnly");
    options.Conventions.AuthorizePage("/Projects/Proposals", "ClientOnly");
    options.Conventions.AuthorizeFolder("/Proposals", "FreelancerOnly");
    options.Conventions.AuthorizeFolder("/Admin", "AdminOnly");
    options.Conventions.AuthorizeFolder("/Management", "ManagerOnly");
});
builder.Services.AddHiringServices();
builder.Services.AddSingleton<ISqlConnectionFactory, SqlConnectionFactory>();
builder.Services.AddScoped<IAccountRepository, SqlAccountRepository>();
builder.Services.AddScoped<IPasswordHasher<AccountCredential>, PasswordHasher<AccountCredential>>();
builder.Services.AddScoped<CurrentUserService>();
builder.Services.AddScoped<LiveDatabase>();
builder.Services.AddAuthentication(CookieAuthenticationDefaults.AuthenticationScheme)
    .AddCookie(options =>
    {
        options.LoginPath = "/Account/Login";
        options.AccessDeniedPath = "/Account/AccessDenied";
        options.Cookie.Name = "AiFreelanceHub.Auth";
        options.Cookie.HttpOnly = true;
        options.Cookie.SameSite = SameSiteMode.Lax;
        options.Cookie.SecurePolicy = CookieSecurePolicy.Always;
        options.SlidingExpiration = true;
        options.ExpireTimeSpan = TimeSpan.FromHours(8);
        options.Events.OnValidatePrincipal = async context =>
        {
            var principal = context.Principal;
            var email = principal?.Identity?.Name;
            var accounts = context.HttpContext.RequestServices.GetRequiredService<IAccountRepository>();
            var account = email is null ? null : await accounts.FindByEmailAsync(email, context.HttpContext.RequestAborted);
            if (account is null || principal is null || account.AccountStatus != "Active" ||
                !principal.IsInRole(account.Role) ||
                principal.FindFirst("ClientId")?.Value != account.ClientId?.ToString(System.Globalization.CultureInfo.InvariantCulture) ||
                principal.FindFirst("FreelancerId")?.Value != account.FreelancerId?.ToString(System.Globalization.CultureInfo.InvariantCulture) ||
                principal.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value != account.AccountId.ToString(System.Globalization.CultureInfo.InvariantCulture))
            {
                context.RejectPrincipal();
                await context.HttpContext.SignOutAsync();
            }
        };
    });
builder.Services.AddAuthorization(options =>
{
    options.AddPolicy("MarketplaceMember", policy => policy.RequireRole("Client", "Freelancer"));
    options.AddPolicy("ClientOnly", policy => policy.RequireRole("Client"));
    options.AddPolicy("FreelancerOnly", policy => policy.RequireRole("Freelancer"));
    options.AddPolicy("AdminOnly", policy => policy.RequireRole("Admin"));
    options.AddPolicy("ManagerOnly", policy => policy.RequireRole("Manager"));
});

var app = builder.Build();

// Configure the HTTP request pipeline.
if (!app.Environment.IsDevelopment())
{
    app.UseExceptionHandler("/Error");
    // The default HSTS value is 30 days. You may want to change this for production scenarios, see https://aka.ms/aspnetcore-hsts.
    app.UseHsts();
}

app.UseHttpsRedirection();

app.UseRouting();

app.UseAuthentication();
app.UseAuthorization();

app.MapStaticAssets();
app.MapRazorPages().WithStaticAssets();

app.Run();
