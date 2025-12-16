"""
Cortex Analyst Streamlit Application
====================================

A Streamlit-based chat interface for interacting with Snowflake's Cortex Analyst API.
This application provides a conversational interface for querying data using natural language,
with automatic SQL generation and execution capabilities.

Key Features:
- Natural language to SQL conversion via Cortex Analyst
- Interactive chat interface with conversation history
- SQL query visualization and result display
- Feedback collection for query improvement
- Support for multiple authentication modes (OAuth and PAT)

Authentication Modes:
- OAuth Mode: Uses Snowflake service tokens for in-platform deployment
- Local Mode: Uses Personal Access Token (PAT) for development and testing

Security Notes:
- Authentication headers are centralized and explicitly managed
- TLS verification can be disabled via VERIFY_TLS environment variable (not recommended for production)
- PAT tokens should be stored securely in Streamlit secrets
"""
from __future__ import annotations

import json
import os
import time
import logging
from datetime import datetime
from typing import Dict, List, Optional, Tuple, Union

import pandas as pd
import requests
import streamlit as st

from snowflake.snowpark import Session
from snowflake.snowpark.exceptions import SnowparkSQLException
import snowflake.connector

# =============================================================================
# LOGGING CONFIGURATION
# =============================================================================
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)


# =============================================================================
# APPLICATION CONFIGURATION
# =============================================================================
# Available semantic models for Cortex Analyst queries
AVAILABLE_SEMANTIC_VIEWS = [
    "sf_edw_db.curated.SF_EDW_CLINICAL_ANALYST",
]

# API timeout configurations
API_TIMEOUT_MS = 50000  # Cortex Analyst API timeout in milliseconds
REQUEST_TIMEOUT_S = max(5, API_TIMEOUT_MS // 1000)  # HTTP request timeout with minimum 5 seconds

# TLS verification setting - can be disabled for secured environments
# Set VERIFY_TLS=false in environment variables (NOT recommended for production)
VERIFY_TLS = os.getenv("VERIFY_TLS", "true").lower() not in {"0", "false", "no"}

# =============================================================================
# AUTHENTICATION TOKEN UTILITIES
# =============================================================================

def _read_service_oauth_token_file(path: str = "/snowflake/session/token") -> Optional[str]:
    """
    Read the service OAuth token from the Snowflake container token file.
    
    Snowflake provides a short-lived service OAuth token in containerized environments
    at a standard file path. This token is used for service-to-service authentication.
    
    Args:
        path: Path to the token file (default: "/snowflake/session/token")
        
    Returns:
        The token string if found, None if file doesn't exist or can't be read
    """
    try:
        with open(path, "r") as f:
            return f.read().strip()
    except Exception as e:
        logger.debug(f"No token file available at {path}: {e}")
        return None


def _get_ingress_user_token() -> Optional[str]:
    """
    Extract the current user's token from Streamlit context headers.
    
    When running in Snowflake's Streamlit environment, user-specific tokens
    are passed through HTTP headers. This enables user-impersonation for
    service accounts to act on behalf of the authenticated user.
    
    Returns:
        The user token if available in headers, None otherwise
    """
    try:
        return st.context.headers.get("Sf-Context-Current-User-Token")
    except Exception as e:
        logger.debug(f"Unable to read Sf-Context-Current-User-Token: {e}")
        return None


# =============================================================================
# CONNECTION AND AUTHENTICATION HEADER MANAGEMENT
# =============================================================================

def create_connection_and_headers() -> Tuple[snowflake.connector.SnowflakeConnection, Dict[str, str]]:
    """
    Create a Snowflake connection and corresponding HTTP headers for API calls.
    
    This function handles two authentication modes:
    
    1. OAuth Mode (In-Snowflake deployment):
       - Detects service OAuth token at /snowflake/session/token
       - Optionally chains with user token for impersonation (service.user)
       - Uses OAuth authenticator with Snowflake driver
       - Generates "Snowflake Token" authorization headers for REST APIs
    
    2. Local Mode (Development/Testing):
       - Falls back when no service token file exists
       - Uses Personal Access Token (PAT) from Streamlit secrets
       - Generates Bearer token authorization headers
       - Includes X-Snowflake-Authorization-Token-Type header
    
    Returns:
        Tuple of (connection, headers) where:
        - connection: Active Snowflake database connection
        - headers: Dict of HTTP headers for Cortex Analyst API calls
        
    Raises:
        Various connection exceptions if authentication fails
    """

    token_path = "/snowflake/session/token"
    service_token = _read_service_oauth_token_file(token_path)

    if service_token:  # OAuth mode - running in Snowflake environment
        st.write("Using OAuth token for Snowflake connection")
        ingress_user_token = _get_ingress_user_token()

        # Chain service and user tokens for impersonation when user token is available
        effective_token = (
            f"{service_token}.{ingress_user_token}" if ingress_user_token else service_token
        )
        st.write("Creating a session on behalf of user." if ingress_user_token else "Creating a session as service user.")

        creds = {
            "host": os.getenv("SNOWFLAKE_HOST"),
            "port": os.getenv("SNOWFLAKE_PORT"),
            "protocol": "https",
            "account": os.getenv("SNOWFLAKE_ACCOUNT"),
            "authenticator": "oauth",
            "token": effective_token,
            "warehouse": os.getenv("SF_WAREHOUSE", "COMPUTE_WH"),
            "database": os.getenv("SF_DB", "SF_EDW_DB"),
            "schema": os.getenv("SF_SCHEMA", "CURATED"),
            "client_session_keep_alive": True,
        }

        conn = snowflake.connector.connect(**creds)

        # Build REST API headers using the driver's active token
        # This ensures token consistency between connection and API calls
        headers: Dict[str, str] = {
            "Authorization": f'Snowflake Token="{conn.rest.token}"',
            "Content-Type": "application/json",
            "Accept": "application/json",
        }
        return conn, headers

    # Local mode - using Personal Access Token for development
    st.write("Running local")

    pat = st.secrets["se_sandbox_pat"]["pat"]
    account = st.secrets["se_sandbox_pat"]["account"]
    user = st.secrets["se_sandbox_pat"]["user"]
    warehouse = st.secrets["se_sandbox_pat"]["warehouse"]
    role = st.secrets["se_sandbox_pat"]["role"]

    creds = {
        "account": account,
        "user": user,
        "password": pat,
        "warehouse": warehouse,
        "role": role,
        "client_session_keep_alive": True,
    }
    conn = snowflake.connector.connect(**creds)

    headers = {
        "X-Snowflake-Authorization-Token-Type": "PROGRAMMATIC_ACCESS_TOKEN",
        "Content-Type": "application/json",
        "Accept": "application/json",
        "Authorization": f"Bearer {pat}",
    }
    return conn, headers


def force_browser_refresh():
    st.markdown("""
        <script>
            window.location.reload();
        </script>
    """, unsafe_allow_html=True)

# =============================================================================
# STREAMLIT APPLICATION COMPONENTS
# =============================================================================

def _ensure_session_state():
    """
    Initialize Streamlit session state if not already present.
    
    Ensures all required session state variables exist before the app runs.
    """
    if "messages" not in st.session_state:
        reset_session_state()


def reset_session_state():
    """
    Reset all session state variables to their initial values.
    
    Called when starting a new chat session or changing semantic models.
    Clears conversation history, suggestions, warnings, and form states.
    """
    st.session_state.messages = []
    st.session_state.active_suggestion = None
    st.session_state.warnings = []
    st.session_state.form_submitted = {}


def show_header_and_sidebar():
    """
    Display the main application header and sidebar controls.
    
    Sets up the page title, welcome message, semantic model selector,
    and chat history controls in the sidebar.
    """
    st.title("Cortex Analyst")
    st.markdown("Welcome to Cortex Analyst! Type your questions below to interact with your data.")

    with st.sidebar:
        st.logo("https://upload.wikimedia.org/wikipedia/commons/e/e9/Edwards_Lifesciences.svg", size="large")
        st.divider()
        st.selectbox(
            "Selected semantic model:",
            AVAILABLE_SEMANTIC_VIEWS,
            format_func=lambda s: s.split("/")[-1],
            key="selected_semantic_view",
            on_change=reset_session_state,
        )
        st.divider()
        _, btn_container, _ = st.columns([2, 6, 2])
        if btn_container.button("Clear Chat History", use_container_width=True):
            reset_session_state()


def handle_user_inputs():
    """
    Process user input from chat input field or suggestion buttons.
    
    Handles both direct text input and clicks on suggestion buttons,
    forwarding the input to the main processing function.
    """
    user_input = st.chat_input("What is your question?")
    if user_input:
        process_user_input(user_input)
    elif st.session_state.active_suggestion is not None:
        suggestion = st.session_state.active_suggestion
        st.session_state.active_suggestion = None
        process_user_input(suggestion)


def handle_error_notifications():
    """
    Display error notifications as toast messages.
    
    Shows API error notifications and clears the notification flag
    after displaying to prevent repeated notifications.
    """
    if st.session_state.get("fire_API_error_notify"):
        st.toast("An API error has occurred!", icon="🚨")
        st.session_state["fire_API_error_notify"] = False


def display_warnings():
    """
    Display any warnings returned by the Cortex Analyst API.
    
    Warnings are typically non-fatal issues like data quality concerns
    or query interpretation uncertainties.
    """
    for warning in st.session_state.warnings:
        st.warning(warning.get("message", str(warning)), icon="⚠️")


# =============================================================================
# HTTP REQUEST UTILITIES
# =============================================================================

def _build_endpoints(conn: snowflake.connector.SnowflakeConnection) -> Tuple[str, str]:
    """
    Construct the Cortex Analyst API endpoint URLs from the connection.
    
    Args:
        conn: Active Snowflake connection
        
    Returns:
        Tuple of (message_url, feedback_url) for the Cortex Analyst APIs
        
    Note:
        The message endpoint requires underscores replaced with hyphens in the hostname
    """
    host = getattr(conn, "host", None) or getattr(conn, "rest", None).host
    # Cortex v2 message endpoint requires hyphenated hostname format
    api_host = host.replace("_", "-")
    message_url = f"https://{api_host}/api/v2/cortex/analyst/message"
    feedback_url = f"https://{host}/api/v2/cortex/analyst/feedback"
    return message_url, feedback_url


def _post_json(url: str, headers: Dict[str, str], body: Dict) -> requests.Response:
    """
    Make a JSON POST request with proper error handling.
    
    Args:
        url: Target URL for the request
        headers: HTTP headers to include
        body: JSON payload to send
        
    Returns:
        HTTP response object
        
    Raises:
        RuntimeError: If the HTTP request fails
    """
    try:
        resp = requests.post(url=url, headers=headers, json=body, timeout=REQUEST_TIMEOUT_S, verify=VERIFY_TLS)
        return resp
    except requests.RequestException as e:
        raise RuntimeError(f"HTTP request failed: {e}")


# =============================================================================
# CHAT CONVERSATION FLOW
# =============================================================================

def process_user_input(prompt: str):
    """
    Process a user's input message and get a response from Cortex Analyst.
    
    This function handles the complete conversation flow:
    1. Adds user message to conversation history
    2. Displays user message in chat interface
    3. Calls Cortex Analyst API for response
    4. Handles both successful responses and errors
    5. Updates session state and triggers UI refresh
    
    Args:
        prompt: The user's input text or question
    """
    st.session_state.warnings = []

    new_user_message = {"role": "user", "content": [{"type": "text", "text": prompt}]}
    st.session_state.messages.append(new_user_message)

    with st.chat_message("user"):
        user_msg_index = len(st.session_state.messages) - 1
        display_message(new_user_message["content"], user_msg_index)

    with st.chat_message("analyst"):
        with st.spinner("Waiting for Analyst's response..."):
            time.sleep(0.5)  # Brief pause for better UX
            response, error_msg = get_analyst_response(st.session_state.messages)
            if error_msg is None:
                analyst_message = {
                    "role": "analyst",
                    "content": response["message"]["content"],
                    "request_id": response.get("request_id"),
                }
            else:
                analyst_message = {
                    "role": "analyst",
                    "content": [{"type": "text", "text": error_msg}],
                    "request_id": response.get("request_id"),
                }
                st.session_state["fire_API_error_notify"] = True

            if "warnings" in response:
                st.session_state.warnings = response["warnings"]

            st.session_state.messages.append(analyst_message)
            st.rerun()


def get_analyst_response(messages: List[Dict]) -> Tuple[Dict, Optional[str]]:
    """
    Send a conversation to the Cortex Analyst API and return the response.
    
    Args:
        messages: List of conversation messages in OpenAI format
        
    Returns:
        Tuple of (response_dict, error_message) where:
        - response_dict: Parsed API response or minimal dict with request_id
        - error_message: None if successful, formatted error string if failed
    """
    request_body = {
        "messages": messages,
        "semantic_models": [{"semantic_view": f"{st.session_state.selected_semantic_view}"}]
    }

    message_url, _ = _build_endpoints(st.session_state.ingress_CONN)
    resp = _post_json(message_url, st.session_state.auth_headers, request_body)

    # Parse JSON response with fallback for non-JSON responses
    try:
        parsed = resp.json()
    except ValueError:
        parsed = {"message": {"content": [{"type": "text", "text": resp.text}]}}

    if resp.status_code < 400:
        return parsed, None

    # Format error message for display
    request_id = parsed.get("request_id")
    error_code = parsed.get("error_code")
    message_text = parsed.get("message", parsed)
    error_msg = (
        f"""
        🚨 An Analyst API error has occurred 🚨

        * response code: `{resp.status_code}`
        * request-id: `{request_id}`
        * error code: `{error_code}`

        Message:
        ```
        {message_text}
        ```
        """
    )
    return {"request_id": request_id}, error_msg


# =============================================================================
# CONVERSATION USER INTERFACE
# =============================================================================

def display_conversation():
    """
    Display the entire conversation history in the chat interface.
    
    Renders all messages from the session state, handling both user
    and analyst messages with appropriate formatting and features.
    """
    for idx, message in enumerate(st.session_state.messages):
        role = message["role"]
        content = message["content"]
        with st.chat_message(role):
            if role == "analyst":
                display_message(content, idx, message.get("request_id"))
            else:
                display_message(content, idx)


def display_message(
    content: List[Dict[str, Union[str, Dict]]],
    message_index: int,
    request_id: Optional[str] = None,
):
    """
    Display a single message with all its content components.
    
    Handles different content types returned by Cortex Analyst:
    - text: Regular markdown text
    - suggestions: Interactive suggestion buttons
    - sql: SQL queries with execution and visualization
    
    Args:
        content: List of content items from the message
        message_index: Index of this message in the conversation
        request_id: Optional request ID for feedback collection
    """
    for item in content:
        t = item.get("type")
        if t == "text":
            st.markdown(item.get("text", ""))
        elif t == "suggestions":
            for sidx, suggestion in enumerate(item.get("suggestions", [])):
                if st.button(suggestion, key=f"suggestion_{message_index}_{sidx}"):
                    st.session_state.active_suggestion = suggestion
        elif t == "sql":
            display_sql_query(item.get("statement", ""), message_index, item.get("confidence"), request_id)


@st.cache_data(show_spinner=False)
def get_query_exec_result(query: str) -> Tuple[Optional[pd.DataFrame], Optional[str]]:
    """
    Execute a SQL query and return the results as a pandas DataFrame.
    
    This function is cached to avoid re-executing identical queries.
    
    Args:
        query: SQL query string to execute
        
    Returns:
        Tuple of (dataframe, error_message) where:
        - dataframe: Query results if successful, None if failed
        - error_message: None if successful, error string if failed
    """
    try:
        df = st.session_state.ingress_session.sql(query).to_pandas()
        return df, None
    except SnowparkSQLException as e:
        return None, str(e)


def display_sql_confidence(confidence: Optional[dict]):
    """
    Display confidence information including verified query details.
    
    Shows information about any verified queries that were used as a basis
    for generating the current SQL, helping users understand query provenance.
    
    Args:
        confidence: Confidence metadata from the Analyst API response
    """
    if not confidence:
        return
    verified_query_used = confidence.get("verified_query_used")
    with st.popover(
        "Verified Query Used",
        help=(
            "The verified query from Verified Query Repository used to generate this SQL"
        ),
    ):
        if not verified_query_used:
            st.text("No verified query was used to generate this SQL answer")
            return
        st.text(f"Name: {verified_query_used.get('name')}")
        st.text(f"Question: {verified_query_used.get('question')}")
        st.text(f"Verified by: {verified_query_used.get('verified_by')}")
        verified_at = verified_query_used.get("verified_at")
        if verified_at is not None:
            st.text(f"Verified at: {datetime.fromtimestamp(verified_at)}")
        st.text("SQL query:")
        st.code(verified_query_used.get("sql", ""), language="sql", wrap_lines=True)


def display_sql_query(sql: str, message_index: int, confidence: Optional[dict], request_id: Optional[str] = None):
    """
    Display a SQL query with execution results and interactive features.
    
    Shows the generated SQL in a collapsible section, executes it, and displays
    results in both tabular and chart formats. Also provides feedback collection.
    
    Args:
        sql: The SQL query string to display and execute
        message_index: Index for unique widget keys
        confidence: Confidence metadata from the API
        request_id: Optional request ID for feedback collection
    """
    with st.expander("SQL Query", expanded=False):
        st.code(sql, language="sql")
        display_sql_confidence(confidence)

    with st.expander("Results", expanded=True):
        with st.spinner("Running SQL..."):
            df, err_msg = get_query_exec_result(sql)
            if df is None:
                st.error(f"Could not execute generated SQL query. Error: {err_msg}")
            elif df.empty:
                st.write("Query returned no data")
            else:
                data_tab, chart_tab = st.tabs(["Data 📄", "Chart 📉"])
                with data_tab:
                    st.dataframe(df, use_container_width=True)
                with chart_tab:
                    display_charts_tab(df, message_index)
    if request_id:
        display_feedback_section(request_id)


def display_charts_tab(df: pd.DataFrame, message_index: int) -> None:
    """
    Display interactive chart options for query results.
    
    Allows users to select X/Y axes and chart type for visualizing
    the query results. Requires at least 2 columns for charting.
    
    Args:
        df: Query results DataFrame
        message_index: Index for unique widget keys
    """
    if len(df.columns) >= 2:
        all_cols = list(df.columns)
        col1, col2 = st.columns(2)
        x_col = col1.selectbox("X axis", all_cols, key=f"x_col_select_{message_index}")
        y_choices = [c for c in all_cols if c != x_col]
        y_col = col2.selectbox("Y axis", y_choices, key=f"y_col_select_{message_index}")
        chart_type = st.selectbox("Select chart type", ["Line Chart 📈", "Bar Chart 📊"], key=f"chart_type_{message_index}")
        if chart_type == "Line Chart 📈":
            st.line_chart(df.set_index(x_col)[y_col])
        else:
            st.bar_chart(df.set_index(x_col)[y_col])
    else:
        st.write("At least 2 columns are required")


def display_feedback_section(request_id: str):
    """
    Display a feedback collection interface for SQL queries.
    
    Allows users to rate queries and provide optional feedback messages.
    Tracks submission state to prevent duplicate submissions.
    
    Args:
        request_id: Unique identifier for the query to collect feedback on
    """
    with st.popover("📝 Query Feedback"):
        state = st.session_state.form_submitted.get(request_id)
        if not state:
            with st.form(f"feedback_form_{request_id}", clear_on_submit=True):
                positive = st.radio("Rate the generated SQL", options=["👍", "👎"], horizontal=True) == "👍"
                feedback_message = st.text_input("Optional feedback message")
                submitted = st.form_submit_button("Submit")
                if submitted:
                    err_msg = submit_feedback(request_id, positive, feedback_message)
                    st.session_state.form_submitted[request_id] = {"error": err_msg}
                    st.rerun()
        else:
            if state.get("error") is None:
                st.success("Feedback submitted", icon="✅")
            else:
                st.error(state["error"]) 


def submit_feedback(request_id: str, positive: bool, feedback_message: str) -> Optional[str]:
    """
    Submit user feedback for a query to the Cortex Analyst Feedback API.
    
    Args:
        request_id: Unique identifier for the query being rated
        positive: True for positive feedback, False for negative
        feedback_message: Optional text feedback from the user
        
    Returns:
        None if successful, formatted error message string if failed
    """
    _, feedback_url = _build_endpoints(st.session_state.ingress_CONN)
    request_body = {
        "request_id": request_id,
        "positive": positive,
        "feedback_message": feedback_message,
    }
    resp = _post_json(feedback_url, st.session_state.auth_headers, request_body)

    if resp.status_code == 200:
        return None

    try:
        parsed = resp.json()
    except ValueError:
        parsed = {"message": resp.text}

    err_msg = f"""
        🚨 An Analyst API error has occurred 🚨
        
        * response code: `{resp.status_code}`
        * request-id: `{parsed.get('request_id')}`
        * error code: `{parsed.get('error_code')}`
        
        Message:
        ```
        {parsed.get('message')}
        ```
        """
    return err_msg


# =============================================================================
# APPLICATION BOOTSTRAP AND MAIN FUNCTION
# =============================================================================

def main():
    """
    Main application entry point.
    
    Sets up the Streamlit application by:
    1. Initializing session state
    2. Creating Snowflake connection and authentication headers
    3. Setting up Snowpark session
    4. Resolving user context
    5. Displaying the UI and handling interactions
    """
    _ensure_session_state()

    # Create connection and authentication headers once per run
    try:
        conn, headers = create_connection_and_headers()
        st.session_state.ingress_CONN = conn
        st.session_state.auth_headers = headers
    except Exception as e:
        logger.error("Failed to create Snowflake connection: %s Refresh now", e)
        #st.info(f"Failed to create Snowflake connection: {e} Refresh now")
        force_browser_refresh()

    # Create Snowpark session for SQL execution
    st.session_state.ingress_session = Session.builder.configs({"connection": st.session_state.ingress_CONN}).create()

    st.write(st.session_state.ingress_session.sql("select current_user(), current_role()").collect())

    # Resolve current user from context or connection
    try:
        st.session_state.user_name = st.context.headers["Sf-Context-Current-User"]
    except Exception:
        st.session_state.user_name = st.session_state.ingress_session.get_current_user()

    # Display user information for debugging
    st.write(f"User is: {st.session_state.ingress_session.get_current_user()}")
    st.write(f"Context user is: {st.session_state.user_name}")

    show_header_and_sidebar()

    # Initialize conversation with a default question if empty
    if len(st.session_state.messages) == 0:
        process_user_input("What questions can I ask?")

    # Render the main application components
    display_conversation()
    handle_user_inputs()
    handle_error_notifications()
    display_warnings()


if __name__ == "__main__":
    main()
