using Microsoft.Data.SqlClient;

namespace AiFreelanceHub.Web.Data;

public interface ISqlConnectionFactory
{
    SqlConnection CreateConnection();
}
