using Microsoft.Extensions.DependencyInjection.Extensions;

namespace AiFreelanceHub.Web.Hiring;

public static class HiringServiceExtensions
{

    // called once from Program.cs
    public static IServiceCollection AddHiringServices(this IServiceCollection services)
    {
        services.AddHttpContextAccessor();
        services.AddSingleton<HiringDb>();
        services.AddScoped<ProjectRepository>();
        services.AddScoped<ProposalRepository>();
        services.AddScoped<LookupRepository>();

        // TryAdd keeps another ICurrentUser if it was registered earlier
        services.TryAddScoped<ICurrentUser, ClaimsCurrentUser>();

        return services;
    }
}
