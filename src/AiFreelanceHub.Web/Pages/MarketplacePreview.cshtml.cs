using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;

namespace AiFreelanceHub.Web.Pages;

public class MarketplacePreviewModel(IHostEnvironment environment) : PageModel
{
    private static readonly Listing[] Services =
    [
        new("Chatbot development", "Nimal Silva", "Conversation AI",
            "Build a support assistant that answers questions from your own documents.",
            "FAQ assistants, multilingual support, and help-desk automation.", "Chatbots"),
        new("Invoice and receipt extraction", "Shreya Fernando", "Document AI",
            "Turn invoices, receipts, and forms into structured records.",
            "OCR prototypes, field validation, and export to spreadsheets.", "Document AI"),
        new("Demand forecasting", "Kavindu Perera", "Data and analytics",
            "Estimate future demand from historical orders and sales.",
            "Weekly forecasts, accuracy checks, and a clear handover.", "Analytics")
    ];

    private static readonly Listing[] Projects =
    [
        new("Customer support chatbot", "Harbor Retail", "LKR 45,000",
            "Build a chatbot that answers common questions from the store FAQ.",
            "Deliver a working prototype and instructions for updating the FAQ.", "Chatbots"),
        new("Invoice OCR prototype", "Northline Supply", "LKR 65,000",
            "Extract supplier names, invoice numbers, and totals from PDFs.",
            "Demo extraction against a small set of sample invoices.", "Document AI"),
        new("Retail demand forecasting", "Cedar Market", "LKR 75,000",
            "Forecast weekly demand using historical sales.",
            "Include a baseline forecast and a simple accuracy report.", "Analytics")
    ];

    public string View { get; private set; } = "hire";
    public string Query { get; private set; } = "";
    public bool IsWork => View == "work";
    public bool IsAdmin => View == "admin";
    public IReadOnlyList<Listing> Results { get; private set; } = [];

    public IActionResult OnGet(string? view, string? q)
    {
        if (!environment.IsDevelopment()) return NotFound();

        View = view is "work" or "admin" ? view : "hire";
        Query = (q ?? "").Trim();
        if (Query.Length > 80) Query = Query[..80];

        Results = (IsWork ? Projects : Services)
            .Where(item => item.Matches(Query))
            .ToArray();

        return Page();
    }

    public sealed record Listing(string Title, string Owner, string Meta, string Summary, string Detail, string Category)
    {
        public bool Matches(string query) =>
            Title.Contains(query, StringComparison.OrdinalIgnoreCase) ||
            Owner.Contains(query, StringComparison.OrdinalIgnoreCase) ||
            Category.Contains(query, StringComparison.OrdinalIgnoreCase) ||
            Summary.Contains(query, StringComparison.OrdinalIgnoreCase);
    }
}
