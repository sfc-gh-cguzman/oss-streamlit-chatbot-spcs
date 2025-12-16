use role sysadmin;
use schema sf_edw_db.utils;

create service sf_edw_db_chatbot_svc
    in compute pool sf_edw_db_compute_pool
    from specification 
    $$
    spec:
      containers:
        - name: sf-edw-db-oss-chatbot-api
          image: sfsenorthamerica-cguzman-aws-us-west-2.registry.snowflakecomputing.com/sf_edw_db/utils/sf_edw_db_image_repository/oss_streamlit_analyst:latest
          env:
            SF_DB: SF_EDW_DB
            SF_SCHEMA: CURATED
            SF_WAREHOUSE: COMPUTE_WH
      endpoints:
        - name: sf-edw-db-oss-chatbot-api
          port: 8501
          public: true
      networkPolicyConfig:
          allowInternetEgress: true
    capabilities:
        securityContext:
          executeAsCaller: true
   $$
;

alter service sf_edw_db_chatbot_svc set external_access_integrations=(sf_edw_db_allow_all_eai);


describe service sf_edw_db_chatbot_svc;
--grab the ingress url
show endpoints in service sf_edw_db_chatbot_svc;

show endpoints in service sf_edw_db_chatbot_svc
->> select "ingress_url" from $1;


USE ROLE SECURITYADMIN;
-- Permissions to resolve the table's name.
GRANT CALLER USAGE ON DATABASE SF_EDW_DB TO ROLE SYSADMIN;
GRANT CALLER USAGE ON SCHEMA CURATED TO ROLE SYSADMIN;
GRANT CALLER USAGE ON SCHEMA UTILS TO ROLE SYSADMIN;

-- Permissions to use a warehouse
GRANT CALLER USAGE ON WAREHOUSE COMPUTE_WH TO ROLE SYSADMIN;
-- Permissions to query the table.

SHOW VIEWS IN SCHEMA CURATED;
GRANT CALLER SELECT ON TABLE SF_EDW_DB.CURATED.VW_DEVICES_MASTER TO ROLE SYSADMIN;
GRANT CALLER SELECT ON TABLE SF_EDW_DB.CURATED.VW_IMPLANT_DETAILS TO ROLE SYSADMIN;
GRANT CALLER SELECT ON TABLE SF_EDW_DB.CURATED.VW_ADVERSE_EVENT_DETAILS TO ROLE SYSADMIN;
GRANT CALLER SELECT ON TABLE SF_EDW_DB.CURATED.VW_DEVICE_RECALL_DETAILS TO ROLE SYSADMIN;
GRANT CALLER SELECT ON TABLE SF_EDW_DB.CURATED.VW_CLINICAL_TRIAL_DETAILS TO ROLE SYSADMIN;
GRANT CALLER SELECT ON TABLE SF_EDW_DB.CURATED.VW_TRIAL_PARTICIPANT_DETAILS TO ROLE SYSADMIN;

GRANT CALLER SELECT ON SEMANTIC VIEW CURATED.SF_EDW_CLINICAL_ANALYST TO ROLE SYSADMIN;