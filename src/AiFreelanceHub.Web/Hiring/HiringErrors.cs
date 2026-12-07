using Microsoft.Data.SqlClient;

namespace AiFreelanceHub.Web.Hiring;

// Turns a SQL error into a message the user can understand.
public static class HiringErrors
{
    public static string ToUserMessage(SqlException ex) => ex.Number switch
    {
        // my own errors (53001 and so on) already have a friendly message
        >= 50000 => ex.Message,
        547      => "One of the values is not allowed. Please check the amount, days and status.",
        2601 or 2627 => "That record already exists.",
        _        => "Something went wrong while saving. Please try again."
    };
}
