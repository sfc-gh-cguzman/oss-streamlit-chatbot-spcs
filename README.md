# Streamlit Cortex Analyst Chatbot on SPCS

A production-ready Streamlit chatbot application that leverages Snowflake's Cortex Analyst API to provide a conversational interface for querying clinical data using natural language. The application is containerized and deployed on Snowflake Container Services (SPCS).

## Overview

This project demonstrates how to build and deploy an enterprise-grade chatbot that translates natural language questions into SQL queries, executes them against Snowflake data warehouses, and presents results in an intuitive interface. It showcases Snowflake's AI capabilities through Cortex Analyst API integration with semantic models.

### Key Features

- 🤖 **Natural Language to SQL**: Convert natural language questions into SQL queries using Cortex Analyst
- 💬 **Interactive Chat Interface**: Streamlit-based conversational UI with chat history
- 📊 **Data Visualization**: Automatic chart generation with customizable X/Y axes
- 🔐 **Secure Authentication**: Supports both OAuth (production) and PAT (development) authentication modes
- 👤 **User Impersonation**: Execute queries on behalf of authenticated users in SPCS environment
- 📝 **Query Feedback**: Collect user feedback to improve SQL generation quality
- ⚡ **Real-time Query Execution**: Execute generated SQL and display results immediately
- 🏥 **Clinical Data Domain**: Pre-configured with synthetic clinical trial and medical device data

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     Snowflake Account                        │
│  ┌────────────────────────────────────────────────────────┐ │
│  │         Snowflake Container Services (SPCS)            │ │
│  │  ┌──────────────────────────────────────────────────┐  │ │
│  │  │  Streamlit Chatbot Container                     │  │ │
│  │  │  - OAuth Token Authentication                    │  │ │
│  │  │  - User Impersonation (Caller Rights)            │  │ │
│  │  │  - Cortex Analyst API Client                     │  │ │
│  │  └──────────────────────────────────────────────────┘  │ │
│  └────────────────────────────────────────────────────────┘ │
│                                                               │
│  ┌────────────────────────────────────────────────────────┐ │
│  │  Cortex Analyst Semantic Model                         │ │
│  │  SF_EDW_DB.CURATED.SF_EDW_CLINICAL_ANALYST             │ │
│  └────────────────────────────────────────────────────────┘ │
│                                                               │
│  ┌────────────────────────────────────────────────────────┐ │
│  │  Data Warehouse (SF_EDW_DB)                            │ │
│  │  - Device & Hospital Dimensions                        │ │
│  │  - Implant & Clinical Trial Facts                      │ │
│  │  - Adverse Events & Recalls                            │ │
│  └────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────┘
```

## Prerequisites

- **Snowflake Account** with:
  - ACCOUNTADMIN or SYSADMIN privileges
  - Access to Snowflake Container Services
  - Cortex Analyst feature enabled
- **Docker** (for building container images)
- **SnowSQL CLI** (for deployment automation)
- **Snow CLI** (for image registry operations)

## Project Structure

```
cg-oss-streamlit-chatbot-spcs/
├── app/
│   ├── chat_app.py          # Main Streamlit application
│   ├── Dockerfile            # Container image definition
│   └── requirements.txt      # Python dependencies
└── setup/
    ├── 1-data_setup.sql      # Database, schema, and synthetic data generation
    ├── 2-cortex_setup.sql    # Semantic model creation for Cortex Analyst
    ├── 3-spcs_setup.sql      # SPCS infrastructure (compute pool, image repo)
    ├── 4-build.sh            # Docker build and push automation
    └── 5-create-service.sql  # SPCS service deployment
```

## Installation & Deployment

Follow these steps in order to set up the complete environment:

### Step 1: Data Setup

Execute the data setup script to create the database, schema, and populate with synthetic clinical data:

```sql
-- Run: setup/1-data_setup.sql
-- Creates: SF_EDW_DB database with clinical data warehouse
-- Generates: ~15k rows across 10 tables (devices, hospitals, patients, implants, etc.)
```

This step creates:
- `SF_EDW_DB` database with `CURATED` and `UTILS` schemas
- Dimension tables: Device Families, Devices, Hospitals, Physicians, Patients, Clinical Trials
- Fact tables: Implants, Adverse Events, Device Recalls, Trial Participants
- Analytical views combining dimension and fact data

### Step 2: Cortex Analyst Semantic Model

Create the semantic model that Cortex Analyst will use to understand and query your data:

```sql
-- Run: setup/2-cortex_setup.sql
-- Creates: SF_EDW_DB.CURATED.SF_EDW_CLINICAL_ANALYST semantic view
-- Defines: Tables, dimensions, facts, and time dimensions for natural language queries
```

The semantic model includes:
- 6 analytical views with full descriptions
- 50+ dimensions (device categories, hospital names, trial phases, etc.)
- 30+ facts (counts, costs, durations, etc.)
- Time dimensions for temporal analysis

### Step 3: SPCS Infrastructure

Set up Snowflake Container Services infrastructure:

```sql
-- Run: setup/3-spcs_setup.sql
-- Creates:
--   - Network rules for external access
--   - External access integration
--   - Compute pool (HIGHMEM_X64_S)
--   - Image repository
```

### Step 4: Build and Push Container Image

Build the Docker image and push it to Snowflake's image repository:

```bash
cd setup
./4-build.sh
```

This script:
1. Authenticates with Snowflake image registry
2. Builds the Docker image with linux/amd64 platform
3. Pushes the image to your Snowflake image repository
4. Verifies the image upload

**Note**: Update the registry URL in `4-build.sh` to match your Snowflake account.

### Step 5: Deploy the Service

Deploy the Streamlit chatbot as a Snowflake service:

```sql
-- Run: setup/5-create-service.sql
-- Creates: sf_edw_db_chatbot_svc service
-- Configures:
--   - Execute as caller (user impersonation)
--   - External access integration
--   - Public endpoint on port 8501
--   - Caller permissions on tables and semantic views
```

Retrieve the service URL:

```sql
SHOW ENDPOINTS IN SERVICE sf_edw_db_chatbot_svc;
```

## Usage

### Accessing the Application

1. Navigate to the ingress URL provided by the `SHOW ENDPOINTS` command
2. The application will authenticate using your Snowflake session
3. Start asking questions in natural language!

### Example Questions

The chatbot can answer questions like:

- "What is the total number of adverse events by severity level for Orthopedic devices?"
- "How many clinical trials sponsored by National Institutes of Health are currently Active?"
- "What is the average recall cost for Class III medical devices that were recalled in 2023?"
- "Show me the top 10 hospitals by number of implant procedures"
- "What are the most common adverse event types?"

### Using the Interface

1. **Ask Questions**: Type your question in the chat input box
2. **View SQL**: Expand the "SQL Query" section to see the generated query
3. **Explore Results**: View data in table format or create custom charts
4. **Provide Feedback**: Rate the quality of generated SQL to help improve the system
5. **Follow Suggestions**: Click on suggested follow-up questions
6. **Change Models**: Use the sidebar to switch between semantic models (if multiple are available)

## Configuration

### Environment Variables

The application supports the following environment variables (set in container spec):

- `SF_DB`: Target database (default: `SF_EDW_DB`)
- `SF_SCHEMA`: Target schema (default: `CURATED`)
- `SF_WAREHOUSE`: Compute warehouse (default: `COMPUTE_WH`)
- `VERIFY_TLS`: Enable/disable TLS verification (default: `true`)

### Authentication Modes

#### OAuth Mode (Production - SPCS Deployment)
- Automatically uses service OAuth tokens from `/snowflake/session/token`
- Supports user impersonation via `Sf-Context-Current-User-Token` header
- Queries execute with caller's privileges

#### Local Mode (Development)
- Uses Personal Access Token (PAT) from Streamlit secrets
- Configure in `.streamlit/secrets.toml`:

```toml
[se_sandbox_pat]
account = "your-account"
user = "your-user"
pat = "your-personal-access-token"
warehouse = "COMPUTE_WH"
role = "SYSADMIN"
```

### Customizing Semantic Models

To use different semantic models:

1. Update `AVAILABLE_SEMANTIC_VIEWS` in `app/chat_app.py`:
```python
AVAILABLE_SEMANTIC_VIEWS = [
    "your_db.your_schema.your_semantic_view",
]
```

2. Grant appropriate permissions:
```sql
GRANT CALLER SELECT ON SEMANTIC VIEW your_db.your_schema.your_semantic_view TO ROLE SYSADMIN;
```

## Technical Details

### Key Technologies

- **Streamlit**: Web application framework
- **Snowflake Cortex Analyst API**: Natural language to SQL conversion
- **Snowflake Container Services**: Containerized application hosting
- **Docker**: Container packaging and deployment
- **snowflake-connector-python**: Database connectivity
- **snowflake-snowpark-python**: DataFrame API for query execution

### Security Features

- **Service OAuth Tokens**: Short-lived tokens for service authentication
- **User Impersonation**: Execute queries with caller's privileges
- **Caller Rights**: Fine-grained permission control on tables and views
- **TLS/SSL**: Encrypted communication with Snowflake services
- **Network Policies**: Controlled external access through SPCS network rules

### API Integration

The application integrates with two Cortex Analyst APIs:

1. **Message API** (`/api/v2/cortex/analyst/message`):
   - Accepts natural language questions
   - Returns SQL queries and results
   - Provides query suggestions and confidence metadata

2. **Feedback API** (`/api/v2/cortex/analyst/feedback`):
   - Collects user ratings and feedback
   - Helps improve query generation over time

## Troubleshooting

### Service Not Starting

Check service status:
```sql
CALL SYSTEM$GET_SERVICE_STATUS('sf_edw_db.utils.sf_edw_db_chatbot_svc');
```

View service logs:
```sql
CALL SYSTEM$GET_SERVICE_LOGS('sf_edw_db.utils.sf_edw_db_chatbot_svc', '0', 'sf-edw-db-oss-chatbot-api', 100);
```

### Permission Errors

Ensure all caller permissions are granted:
```sql
-- Re-run the permission grants from 5-create-service.sql
GRANT CALLER USAGE ON DATABASE SF_EDW_DB TO ROLE SYSADMIN;
GRANT CALLER USAGE ON SCHEMA CURATED TO ROLE SYSADMIN;
-- ... etc
```

### Connection Issues

Verify compute pool is active:
```sql
DESCRIBE COMPUTE POOL sf_edw_db_compute_pool;
```

Check external access integration:
```sql
SHOW INTEGRATIONS LIKE 'sf_edw_db_allow_all_eai';
```

## Performance Optimization

### Query Timeout Configuration

Adjust API timeout in `app/chat_app.py`:
```python
API_TIMEOUT_MS = 50000  # Increase for complex queries
```

### Compute Pool Sizing

Scale the compute pool for better performance:
```sql
ALTER COMPUTE POOL sf_edw_db_compute_pool SET
  MAX_NODES = 3
  INSTANCE_FAMILY = HIGHMEM_X64_M;
```

### Caching

The application uses Streamlit's `@st.cache_data` for query results to avoid re-execution of identical queries.

## Development

### Local Development Setup

1. Create a virtual environment:
```bash
python -m venv venv
source venv/bin/activate  # On Windows: venv\Scripts\activate
```

2. Install dependencies:
```bash
pip install -r app/requirements.txt
```

3. Configure Streamlit secrets (`.streamlit/secrets.toml`)

4. Run locally:
```bash
streamlit run app/chat_app.py
```

### Building Custom Images

Modify the `app/Dockerfile` and rebuild:
```bash
docker build --platform linux/amd64 -t your-image-name:tag app/
```

## License

This project is provided as-is for demonstration and educational purposes.

## Support

For issues related to:
- **Snowflake Cortex Analyst**: Consult Snowflake documentation
- **SPCS**: Review Snowflake Container Services documentation
- **Application Code**: Review the inline documentation in `app/chat_app.py`

## Additional Resources

- [Snowflake Cortex Analyst Documentation](https://docs.snowflake.com/en/user-guide/cortex-analyst)
- [Snowflake Container Services Guide](https://docs.snowflake.com/en/developer-guide/snowpark-container-services/overview)
- [Streamlit Documentation](https://docs.streamlit.io)

