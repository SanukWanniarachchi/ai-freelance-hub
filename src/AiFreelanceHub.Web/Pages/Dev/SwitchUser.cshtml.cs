using AiFreelanceHub.Web.Hiring;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;

namespace AiFreelanceHub.Web.Pages.Dev;

// Development only: pretend to be a client or a freelancer by setting a test cookie.
public class SwitchUserModel(IWebHostEnvironment environment) : PageModel
{
    public IActionResult OnGet(string? role, int id)
    {
        // in any other environment this page does not exist
        if (!environment.IsDevelopment())
        {
            return NotFound();
        }

        if (role is not ("client" or "freelancer") || id < 1)
        {
            return BadRequest("Use ?role=client|freelancer&id=1");
        }

        Response.Cookies.Append(ClaimsCurrentUser.DevCookieName, $"{role}:{id}", new CookieOptions
        {
            HttpOnly = true,
            SameSite = SameSiteMode.Lax,
            IsEssential = true
        });

        return RedirectToPage("/Projects/Index");
    }
}
