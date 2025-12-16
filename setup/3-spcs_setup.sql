use role accountadmin;

grant create integration on account to role sysadmin;
grant create compute pool on account to role sysadmin;
grant bind service endpoint on account to role sysadmin;



use role sysadmin;

use schema utils;

create or replace network rule allow_all_rule
  type = 'HOST_PORT'
  mode= 'EGRESS'
  value_list = ('0.0.0.0:443','0.0.0.0:80');

create or replace external access integration sf_edw_db_allow_all_eai
  allowed_network_rules = (allow_all_rule)
  enabled = true; 

CREATE COMPUTE POOL sf_edw_db_compute_pool
  MIN_NODES = 1
  MAX_NODES = 1
  INSTANCE_FAMILY = HIGHMEM_X64_S
  AUTO_RESUME = TRUE;


DESCRIBE COMPUTE POOL sf_edw_db_compute_pool;


USE SCHEMA SF_EDW_DB.UTILS;

CREATE OR REPLACE IMAGE REPOSITORY SF_EDW_DB_IMAGE_REPOSITORY;

DESCRIBE COMPUTE POOL sf_edw_db_compute_pool;
SHOW IMAGE REPOSITORIES;
--sfsenorthamerica-cguzman-aws-us-west-2.registry.snowflakecomputing.com/sf_edw_db/utils/sf_edw_db_image_repository