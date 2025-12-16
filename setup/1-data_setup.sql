use role sysadmin;

create or alter database sf_edw_db;
create or alter schema utils;
create or alter schema curated;




use schema utils;


/*##########################################################
RUN SYNTHETIC DATA GENERATION NOTEBOOK - data_generation.ipynb
##########################################################*/

create or replace procedure run_synthetic_data_generation()
returns string
language python
runtime_version = '3.11'
handler = 'generate'
packages = ('snowflake-snowpark-python', 'faker', 'numpy', 'pandas')
as
$$
from faker import Faker
import datetime
import numpy as np
import pandas as pd

def generate(session):

    fake = Faker()
    Faker.seed(42)
    np.random.seed(42)

    NUM_HOSPITALS = 150
    NUM_PHYSICIANS = 500
    NUM_PATIENTS = 5000
    NUM_DEVICES = 50
    NUM_DEVICE_FAMILIES = 10
    NUM_IMPLANTS = 8000
    NUM_ADVERSE_EVENTS = 400
    NUM_RECALLS = 15
    NUM_CLINICAL_TRIALS = 25
    NUM_TRIAL_PARTICIPANTS = 1200

    res = []  

    # ==================== 1. DEVICE_FAMILIES ====================
    # Product lines for medical devices (cardiovascular, orthopedic, etc.)
    device_families_data = {
        'DEVICE_FAMILY_ID': range(1, NUM_DEVICE_FAMILIES + 1),
        'FAMILY_NAME': [
            'Cardiac Pacemakers', 'Cardiac Defibrillators', 'Heart Valves',
            'Hip Implants', 'Knee Implants', 'Spinal Systems',
            'Surgical Robots', 'Diagnostic Imaging', 'Patient Monitors',
            'Surgical Instruments'
        ],
        'DEVICE_CATEGORY': [
            'Cardiovascular', 'Cardiovascular', 'Cardiovascular',
            'Orthopedic', 'Orthopedic', 'Orthopedic',
            'Surgical', 'Diagnostic', 'Monitoring', 'Surgical'
        ],
        'REGULATORY_CLASS': np.random.choice(['Class I', 'Class II', 'Class III'], NUM_DEVICE_FAMILIES),
        'CREATED_DATE': [fake.date_between(start_date='-5y', end_date='-1y') for _ in range(NUM_DEVICE_FAMILIES)]
    }
    df_device_families = pd.DataFrame(device_families_data)
    res.append(f"✓ Created DEVICE_FAMILIES: {len(df_device_families)} records\n")
    

    # ==================== 2. DEVICES ====================
    # Individual device models within each family
    devices_data = {
        'DEVICE_ID': range(1, NUM_DEVICES + 1),
        'DEVICE_FAMILY_ID': np.random.choice(df_device_families['DEVICE_FAMILY_ID'].values, NUM_DEVICES),
        'DEVICE_MODEL': [f"MODEL-{fake.bothify(text='??###')}" for _ in range(NUM_DEVICES)],
        'DEVICE_NAME': [fake.catch_phrase() for _ in range(NUM_DEVICES)],
        'MANUFACTURER': np.random.choice([
            'MedTech Solutions', 'CardioLife Inc', 'OrthoAdvance Corp',
            'SurgiTech Systems', 'LifeCare Devices', 'BioMed Innovations'
        ], NUM_DEVICES),
        'FDA_APPROVAL_DATE': [fake.date_between(start_date='-10y', end_date='-6m') for _ in range(NUM_DEVICES)],
        'UNIT_COST': np.random.uniform(5000, 150000, NUM_DEVICES).round(2),
        'WARRANTY_YEARS': np.random.choice([1, 2, 3, 5, 10], NUM_DEVICES),
        'STATUS': np.random.choice(['Active', 'Active', 'Active', 'Discontinued'], NUM_DEVICES, p=[0.7, 0.15, 0.1, 0.05])
    }
    df_devices = pd.DataFrame(devices_data)
    res.append(f"✓ Created DEVICES: {len(df_devices)} records\n")
    # ==================== 3. HOSPITALS ====================
    # Healthcare facilities where procedures are performed
    hospitals_data = {
        'HOSPITAL_ID': range(1, NUM_HOSPITALS + 1),
        'HOSPITAL_NAME': [fake.company() + " Medical Center" for _ in range(NUM_HOSPITALS)],
        'HOSPITAL_TYPE': np.random.choice([
            'Academic Medical Center', 'Community Hospital', 'Regional Medical Center',
            'Specialty Hospital', 'Veterans Hospital'
        ], NUM_HOSPITALS),
        'BED_COUNT': np.random.randint(50, 1000, NUM_HOSPITALS),
        'CITY': [fake.city() for _ in range(NUM_HOSPITALS)],
        'STATE': [fake.state_abbr() for _ in range(NUM_HOSPITALS)],
        'ZIP_CODE': [fake.zipcode() for _ in range(NUM_HOSPITALS)],
        'PHONE': [fake.phone_number() for _ in range(NUM_HOSPITALS)],
        'TRAUMA_LEVEL': np.random.choice(['Level I', 'Level II', 'Level III', 'Level IV', None], NUM_HOSPITALS),
        'TEACHING_HOSPITAL': np.random.choice([True, False], NUM_HOSPITALS, p=[0.3, 0.7])
    }
    df_hospitals = pd.DataFrame(hospitals_data)
    res.append(f"✓ Created HOSPITALS: {len(df_hospitals)} records\n")
    # ==================== 4. PHYSICIANS ====================
    # Healthcare professionals performing procedures
    physicians_data = {
        'PHYSICIAN_ID': range(1, NUM_PHYSICIANS + 1),
        'PRIMARY_HOSPITAL_ID': np.random.choice(df_hospitals['HOSPITAL_ID'].values, NUM_PHYSICIANS),
        'NPI_NUMBER': [fake.bothify(text='##########') for _ in range(NUM_PHYSICIANS)],
        'FIRST_NAME': [fake.first_name() for _ in range(NUM_PHYSICIANS)],
        'LAST_NAME': [fake.last_name() for _ in range(NUM_PHYSICIANS)],
    }
    df_physicians = pd.DataFrame(physicians_data)
    res.append(f"✓ Created PHYSICIANS: {len(df_physicians)} records\n")
    # ==================== 5. PATIENTS ====================
    # Patients undergoing procedures
    patients_data = {
        'PATIENT_ID': range(1, NUM_PATIENTS + 1),
        'MRN': [f"MRN-{fake.bothify(text='######')}" for _ in range(NUM_PATIENTS)],
    }
    df_patients = pd.DataFrame(patients_data)
    res.append(f"✓ Created PATIENTS: {len(df_patients)} records\n")
    # ==================== 6. IMPLANTS ====================
    # Implants/procedures performed on patients
    implants_data = {
        'IMPLANT_ID': range(1, NUM_IMPLANTS + 1),
        'PATIENT_ID': np.random.choice(df_patients['PATIENT_ID'].values, NUM_IMPLANTS),
        'DEVICE_ID': np.random.choice(df_devices['DEVICE_ID'].values, NUM_IMPLANTS),
        'PHYSICIAN_ID': np.random.choice(df_physicians['PHYSICIAN_ID'].values, NUM_IMPLANTS),
        'HOSPITAL_ID': np.random.choice(df_hospitals['HOSPITAL_ID'].values, NUM_IMPLANTS),
        'IMPLANT_DATE': [fake.date_between(start_date='-5y', end_date='today') for _ in range(NUM_IMPLANTS)],
        'PROCEDURE_CODE': [f"CPT-{fake.bothify(text='#####')}" for _ in range(NUM_IMPLANTS)],
        'PROCEDURE_NAME': np.random.choice([
            'Pacemaker Implantation', 'ICD Implantation', 'Heart Valve Replacement',
            'Total Hip Arthroplasty', 'Total Knee Arthroplasty', 'Spinal Fusion',
            'Robotic Surgery', 'Diagnostic Procedure'
        ], NUM_IMPLANTS),
        'SURGERY_DURATION_MINS': np.random.randint(30, 480, NUM_IMPLANTS),
        'DEVICE_SERIAL_NUMBER': [fake.bothify(text='SN-########??') for _ in range(NUM_IMPLANTS)],
        'LOT_NUMBER': [fake.bothify(text='LOT-####??') for _ in range(NUM_IMPLANTS)],
        'PROCEDURE_STATUS': np.random.choice(['Completed', 'Completed', 'Completed', 'Completed Successfully', 'Complicated'], 
                                        NUM_IMPLANTS, p=[0.70, 0.15, 0.10, 0.04, 0.01]),

        'TOTAL_COST': np.random.uniform(10000, 250000, NUM_IMPLANTS).round(2),
        'INSURANCE_PAID': np.random.uniform(8000, 220000, NUM_IMPLANTS).round(2),
        'PATIENT_PAID': np.random.uniform(0, 30000, NUM_IMPLANTS).round(2),
        'LENGTH_OF_STAY_DAYS': np.random.randint(0, 14, NUM_IMPLANTS),
        'FOLLOW_UP_REQUIRED': np.random.choice([True, False], NUM_IMPLANTS, p=[0.8, 0.2])
    }
    df_implants = pd.DataFrame(implants_data)
    res.append(f"✓ Created IMPLANTS: {len(df_implants)} records\n")
    # ==================== 7. ADVERSE_EVENTS ====================
    # Complications or issues related to implants
    adverse_events_data = {
        'EVENT_ID': range(1, NUM_ADVERSE_EVENTS + 1),
        'IMPLANT_ID': np.random.choice(df_implants['IMPLANT_ID'].values, NUM_ADVERSE_EVENTS),
        'PATIENT_ID': [df_implants[df_implants['IMPLANT_ID'] == implant_id]['PATIENT_ID'].values[0] 
                       for implant_id in np.random.choice(df_implants['IMPLANT_ID'].values, NUM_ADVERSE_EVENTS)],
        'EVENT_DATE': [fake.date_between(start_date='-4y', end_date='today') for _ in range(NUM_ADVERSE_EVENTS)],
        'EVENT_TYPE': np.random.choice([
            'Device Malfunction', 'Infection', 'Device Migration', 'Lead Fracture',
            'Battery Depletion', 'Rejection', 'Pain', 'Swelling', 'Allergic Reaction'
        ], NUM_ADVERSE_EVENTS),
        'SEVERITY': np.random.choice(['Minor', 'Moderate', 'Severe', 'Life-threatening'], 
                                    NUM_ADVERSE_EVENTS, p=[0.50, 0.30, 0.15, 0.05]),
        'REPORTED_TO_FDA': np.random.choice([True, False], NUM_ADVERSE_EVENTS, p=[0.3, 0.7]),
        'MDR_REPORT_NUMBER': [f"MDR-{fake.bothify(text='########')}" if x else None 
                         for x in np.random.choice([True, False], NUM_ADVERSE_EVENTS, p=[0.3, 0.7])],
        'RESOLUTION': np.random.choice([
            'Device Replacement', 'Medical Intervention', 'Observation', 
            'Surgical Revision', 'Device Removal', 'Ongoing'
        ], NUM_ADVERSE_EVENTS),
        'DAYS_SINCE_IMPLANT': np.random.randint(1, 1825, NUM_ADVERSE_EVENTS),
        'HOSPITALIZATION_REQUIRED': np.random.choice([True, False], NUM_ADVERSE_EVENTS, p=[0.4, 0.6]),
        'EVENT_DESCRIPTION': [fake.sentence(nb_words=15) for _ in range(NUM_ADVERSE_EVENTS)]
    }
    df_adverse_events = pd.DataFrame(adverse_events_data)
    res.append(f"✓ Created ADVERSE_EVENTS: {len(df_adverse_events)} records\n")
    # ==================== 8. DEVICE_RECALLS ====================
    # Recalls/removals of devices
    recalls_data = {
        'RECALL_ID': range(1, NUM_RECALLS + 1),
        'DEVICE_ID': np.random.choice(df_devices['DEVICE_ID'].values, NUM_RECALLS, replace=False),
        'RECALL_DATE': [fake.date_between(start_date='-3y', end_date='today') for _ in range(NUM_RECALLS)],
        'RECALL_NUMBER': [f"RCL-{fake.bothify(text='####-##')}" for _ in range(NUM_RECALLS)],
        'RECALL_CLASS': np.random.choice(['Class I', 'Class II', 'Class III'], NUM_RECALLS, p=[0.15, 0.50, 0.35]),
        'REASON': np.random.choice([
            'Manufacturing Defect', 'Software Error', 'Labeling Issue',
            'Contamination Risk', 'Component Failure', 'Design Flaw'
        ], NUM_RECALLS),
        'AFFECTED_UNITS': np.random.randint(100, 50000, NUM_RECALLS),
        'UNITS_RETURNED': np.random.randint(50, 45000, NUM_RECALLS),
        'RECALL_STATUS': np.random.choice(['Active', 'Closed', 'Ongoing'], NUM_RECALLS, p=[0.2, 0.5, 0.3]),
        'FDA_NOTIFICATION_DATE': [fake.date_between(start_date='-3y', end_date='today') for _ in range(NUM_RECALLS)],
        'ESTIMATED_COST': np.random.uniform(50000, 10000000, NUM_RECALLS).round(2),
        'RECALL_DESCRIPTION': [fake.paragraph(nb_sentences=3) for _ in range(NUM_RECALLS)]
    }
    df_recalls = pd.DataFrame(recalls_data)
    res.append(f"✓ Created DEVICE_RECALLS: {len(df_recalls)} records\n")
    # ==================== 9. CLINICAL_TRIALS ====================
    # Clinical trials for device effectiveness
    clinical_trials_data = {
        'TRIAL_ID': range(1, NUM_CLINICAL_TRIALS + 1),
        'DEVICE_FAMILY_ID': np.random.choice(df_device_families['DEVICE_FAMILY_ID'].values, NUM_CLINICAL_TRIALS),
        'NCT_NUMBER': [f"NCT{fake.bothify(text='########')}" for _ in range(NUM_CLINICAL_TRIALS)],
        'TRIAL_NAME': [fake.catch_phrase() + " Clinical Study" for _ in range(NUM_CLINICAL_TRIALS)],
        'TRIAL_PHASE': np.random.choice(['Phase I', 'Phase II', 'Phase III', 'Phase IV', 'Post-Market'], 
                                    NUM_CLINICAL_TRIALS),
        'START_DATE': [fake.date_between(start_date='-8y', end_date='-1y') for _ in range(NUM_CLINICAL_TRIALS)],
        'END_DATE': [fake.date_between(start_date='-1y', end_date='today') for _ in range(NUM_CLINICAL_TRIALS)],
        'TARGET_ENROLLMENT': np.random.randint(50, 500, NUM_CLINICAL_TRIALS),
        'ACTUAL_ENROLLMENT': np.random.randint(30, 450, NUM_CLINICAL_TRIALS),
        'PRIMARY_INVESTIGATOR': [fake.name() + ", MD" for _ in range(NUM_CLINICAL_TRIALS)],
        'SPONSOR': np.random.choice([
            'MedTech Solutions', 'CardioLife Inc', 'OrthoAdvance Corp',
            'National Institutes of Health', 'University Medical Center'
        ], NUM_CLINICAL_TRIALS),
        'TRIAL_STATUS': np.random.choice(['Completed', 'Active', 'Recruiting', 'Terminated', 'Suspended'], 
                                        NUM_CLINICAL_TRIALS, p=[0.4, 0.25, 0.15, 0.15, 0.05]),
        'PRIMARY_OUTCOME': [fake.sentence(nb_words=12) for _ in range(NUM_CLINICAL_TRIALS)],
        'BUDGET': np.random.uniform(500000, 15000000, NUM_CLINICAL_TRIALS).round(2)
    }
    df_clinical_trials = pd.DataFrame(clinical_trials_data)
    res.append(f"✓ Created CLINICAL_TRIALS: {len(df_clinical_trials)} records\n")
    # ==================== 10. TRIAL_PARTICIPANTS ====================
    # Links patients to clinical trials
    trial_participants_data = {
        'PARTICIPANT_ID': range(1, NUM_TRIAL_PARTICIPANTS + 1),
        'TRIAL_ID': np.random.choice(df_clinical_trials['TRIAL_ID'].values, NUM_TRIAL_PARTICIPANTS),
        'PATIENT_ID': np.random.choice(df_patients['PATIENT_ID'].values, NUM_TRIAL_PARTICIPANTS),
        'ENROLLMENT_DATE': [fake.date_between(start_date='-7y', end_date='-6m') for _ in range(NUM_TRIAL_PARTICIPANTS)],
        'COMPLETION_DATE': [fake.date_between(start_date='-6m', end_date='today') if x else None 
                           for x in np.random.choice([True, False], NUM_TRIAL_PARTICIPANTS, p=[0.7, 0.3])],
        'TREATMENT_ARM': np.random.choice(['Treatment', 'Control', 'Placebo'], NUM_TRIAL_PARTICIPANTS, p=[0.5, 0.3, 0.2]),
        'DROPOUT': np.random.choice([True, False], NUM_TRIAL_PARTICIPANTS, p=[0.15, 0.85]),
        'DROPOUT_REASON': [np.random.choice(['Adverse Event', 'Lost to Follow-up', 'Patient Request', 'Protocol Violation', None])
                           for _ in range(NUM_TRIAL_PARTICIPANTS)],
        'PRIMARY_ENDPOINT_MET': np.random.choice([True, False, None], NUM_TRIAL_PARTICIPANTS, p=[0.55, 0.25, 0.20]),
        'ADVERSE_EVENTS_COUNT': np.random.randint(0, 5, NUM_TRIAL_PARTICIPANTS),
        'FOLLOW_UP_MONTHS': np.random.randint(1, 60, NUM_TRIAL_PARTICIPANTS)
    }
    df_trial_participants = pd.DataFrame(trial_participants_data)
    res.append(f"✓ Created TRIAL_PARTICIPANTS: {len(df_trial_participants)} records\n")

    # ==================== SUMMARY ====================
    res.append("\n" + "="*80 + "\n")
    res.append("CLINICAL DATA WAREHOUSE - DATASET SUMMARY\n")
    res.append("="*8 + "\n")

    datasets = {
        'DEVICE_FAMILIES': df_device_families,
        'DEVICES': df_devices,
        'HOSPITALS': df_hospitals,
        'PHYSICIANS': df_physicians,
        'PATIENTS': df_patients,
        'IMPLANTS': df_implants,
        'ADVERSE_EVENTS': df_adverse_events,
        'DEVICE_RECALLS': df_recalls,
        'CLINICAL_TRIALS': df_clinical_trials,
        'TRIAL_PARTICIPANTS': df_trial_participants
    }

    total_records = 0
    for name, df in datasets.items():
        res.append(f"{name:25s} : {len(df):>6,} records, {len(df.columns):>2} columns")
        total_records += len(df)

    res.append("="*8 + "\n")
    res.append(f"{'TOTAL RECORDS':25s} : {total_records:>6,}\n")
    res.append("="*8 + "\n")

    session.write_pandas(df_device_families, auto_create_table=True, overwrite=True, database='SF_EDW_DB', schema="CURATED", table_name="DIM_DEVICE_FAMILIES")
    session.write_pandas(df_devices, auto_create_table=True, overwrite=True, database='SF_EDW_DB', schema="CURATED", table_name="DIM_DEVICES")
    session.write_pandas(df_hospitals, auto_create_table=True, overwrite=True, database='SF_EDW_DB', schema="CURATED", table_name="DIM_HOSPITALS")
    session.write_pandas(df_physicians, auto_create_table=True, overwrite=True, database='SF_EDW_DB', schema="CURATED", table_name="DIM_PHYSICIANS")
    session.write_pandas(df_patients, auto_create_table=True, overwrite=True, database='SF_EDW_DB', schema="CURATED", table_name="DIM_PATIENTS")
    session.write_pandas(df_implants, auto_create_table=True, overwrite=True, database='SF_EDW_DB', schema="CURATED", table_name="FACT_IMPLANTS")
    session.write_pandas(df_adverse_events, auto_create_table=True, overwrite=True, database='SF_EDW_DB', schema="CURATED", table_name="FACT_ADVERSE_EVENTS")
    session.write_pandas(df_recalls, auto_create_table=True, overwrite=True, database='SF_EDW_DB', schema="CURATED", table_name="FACT_DEVICE_RECALLS")
    session.write_pandas(df_clinical_trials, auto_create_table=True, overwrite=True, database='SF_EDW_DB', schema="CURATED", table_name="DIM_CLINICAL_TRIALS")
    session.write_pandas(df_trial_participants, auto_create_table=True, overwrite=True, database='SF_EDW_DB', schema="CURATED", table_name="FACT_TRIAL_PARTICIPANTS")


    return "Processing completed successfully \n" + "\n".join(res)

$$;

call run_synthetic_data_generation();

-- ==============================================================================
-- ANALYTICAL VIEWS
-- ==============================================================================
CREATE OR REPLACE VIEW SF_EDW_DB.CURATED.VW_DEVICES_MASTER AS
SELECT
    -- Device Info
    d.DEVICE_ID,
    d.DEVICE_FAMILY_ID,
    d.DEVICE_MODEL,
    d.DEVICE_NAME,
    d.MANUFACTURER,
    d.FDA_APPROVAL_DATE,
    d.UNIT_COST,
    d.WARRANTY_YEARS,
    d.STATUS AS DEVICE_STATUS,
    
    -- Device Family Info
    df.FAMILY_NAME,
    df.DEVICE_CATEGORY,
    df.REGULATORY_CLASS,
    df.CREATED_DATE AS FAMILY_CREATED_DATE
FROM
    SF_EDW_DB.CURATED.DIM_DEVICES AS d
LEFT JOIN
    SF_EDW_DB.CURATED.DIM_DEVICE_FAMILIES AS df
    ON d.DEVICE_FAMILY_ID = df.DEVICE_FAMILY_ID;

CREATE OR REPLACE VIEW SF_EDW_DB.CURATED.VW_IMPLANT_DETAILS AS
SELECT
    -- Implant Fact Columns
    f.IMPLANT_ID,
    f.IMPLANT_DATE,
    f.PROCEDURE_CODE,
    f.PROCEDURE_NAME,
    f.SURGERY_DURATION_MINS,
    f.DEVICE_SERIAL_NUMBER,
    f.LOT_NUMBER,
    f.PROCEDURE_STATUS,
    f.TOTAL_COST,
    f.INSURANCE_PAID,
    f.PATIENT_PAID,
    f.LENGTH_OF_STAY_DAYS,
    f.FOLLOW_UP_REQUIRED,
    
    -- Patient Info
    p.PATIENT_ID,
    p.MRN,
    
    -- Device Info (from VW_DEVICES_MASTER)
    dev.DEVICE_ID,
    dev.DEVICE_MODEL,
    dev.DEVICE_NAME,
    dev.MANUFACTURER,
    dev.FDA_APPROVAL_DATE,
    dev.UNIT_COST,
    dev.WARRANTY_YEARS,
    dev.DEVICE_STATUS,
    dev.FAMILY_NAME,
    dev.DEVICE_CATEGORY,
    dev.REGULATORY_CLASS,

    -- Physician Info
    phy.PHYSICIAN_ID,
    phy.NPI_NUMBER,
    phy.FIRST_NAME AS PHYSICIAN_FIRST_NAME,
    phy.LAST_NAME AS PHYSICIAN_LAST_NAME,
    
    -- Procedure Hospital Info
    h_proc.HOSPITAL_ID,
    h_proc.HOSPITAL_NAME AS PROCEDURE_HOSPITAL_NAME,
    h_proc.HOSPITAL_TYPE AS PROCEDURE_HOSPITAL_TYPE,
    h_proc.CITY AS PROCEDURE_HOSPITAL_CITY,
    h_proc.STATE AS PROCEDURE_HOSPITAL_STATE,
    
    -- Physician's Primary Hospital Info
    h_primary.HOSPITAL_NAME AS PHYSICIAN_PRIMARY_HOSPITAL,
    h_primary.STATE AS PHYSICIAN_PRIMARY_HOSPITAL_STATE
    
FROM
    SF_EDW_DB.CURATED.FACT_IMPLANTS AS f
LEFT JOIN
    SF_EDW_DB.CURATED.DIM_PATIENTS AS p
    ON f.PATIENT_ID = p.PATIENT_ID
LEFT JOIN
    SF_EDW_DB.CURATED.VW_DEVICES_MASTER AS dev
    ON f.DEVICE_ID = dev.DEVICE_ID
LEFT JOIN
    SF_EDW_DB.CURATED.DIM_PHYSICIANS AS phy
    ON f.PHYSICIAN_ID = phy.PHYSICIAN_ID
LEFT JOIN
    SF_EDW_DB.CURATED.DIM_HOSPITALS AS h_proc -- Procedure Hospital
    ON f.HOSPITAL_ID = h_proc.HOSPITAL_ID
LEFT JOIN
    SF_EDW_DB.CURATED.DIM_HOSPITALS AS h_primary -- Physician's Primary Hospital
    ON phy.PRIMARY_HOSPITAL_ID = h_primary.HOSPITAL_ID;

CREATE OR REPLACE VIEW SF_EDW_DB.CURATED.VW_ADVERSE_EVENT_DETAILS AS
SELECT
    -- Adverse Event Info
    ae.EVENT_ID,
    ae.EVENT_DATE,
    ae.EVENT_TYPE,
    ae.SEVERITY,
    ae.REPORTED_TO_FDA,
    ae.MDR_REPORT_NUMBER,
    ae.RESOLUTION,
    ae.DAYS_SINCE_IMPLANT,
    ae.HOSPITALIZATION_REQUIRED,
    ae.EVENT_DESCRIPTION,
    
    -- Implant, Patient, Device, and Provider Context (from VW_IMPLANT_DETAILS)
    i.IMPLANT_ID,
    i.IMPLANT_DATE,
    i.PATIENT_ID,
    i.MRN,
    i.DEVICE_ID,
    i.DEVICE_NAME,
    i.MANUFACTURER,
    i.FAMILY_NAME,
    i.DEVICE_CATEGORY,
    i.PHYSICIAN_ID,
    i.PHYSICIAN_LAST_NAME,
    i.HOSPITAL_ID,
    i.PROCEDURE_HOSPITAL_NAME
FROM
    SF_EDW_DB.CURATED.FACT_ADVERSE_EVENTS AS ae
LEFT JOIN
    SF_EDW_DB.CURATED.VW_IMPLANT_DETAILS AS i
    ON ae.IMPLANT_ID = i.IMPLANT_ID;

CREATE OR REPLACE VIEW SF_EDW_DB.CURATED.VW_DEVICE_RECALL_DETAILS AS
SELECT
    -- Recall Info
    r.RECALL_ID,
    r.RECALL_DATE,
    r.RECALL_NUMBER,
    r.RECALL_CLASS,
    r.REASON AS RECALL_REASON,
    r.AFFECTED_UNITS,
    r.UNITS_RETURNED,
    r.RECALL_STATUS,
    r.FDA_NOTIFICATION_DATE,
    r.ESTIMATED_COST AS RECALL_COST,
    r.RECALL_DESCRIPTION,
    
    -- Device Info (from VW_DEVICES_MASTER)
    dev.DEVICE_ID,
    dev.DEVICE_MODEL,
    dev.DEVICE_NAME,
    dev.MANUFACTURER,
    dev.FAMILY_NAME,
    dev.DEVICE_CATEGORY,
    dev.REGULATORY_CLASS AS DEVICE_REGULATORY_CLASS
FROM
    SF_EDW_DB.CURATED.FACT_DEVICE_RECALLS AS r
LEFT JOIN
    SF_EDW_DB.CURATED.VW_DEVICES_MASTER AS dev
    ON r.DEVICE_ID = dev.DEVICE_ID;

CREATE OR REPLACE VIEW SF_EDW_DB.CURATED.VW_CLINICAL_TRIAL_DETAILS AS
SELECT
    -- Trial Info
    ct.TRIAL_ID,
    ct.NCT_NUMBER,
    ct.TRIAL_NAME,
    ct.TRIAL_PHASE,
    ct.START_DATE AS TRIAL_START_DATE,
    ct.END_DATE AS TRIAL_END_DATE,
    ct.TARGET_ENROLLMENT,
    ct.ACTUAL_ENROLLMENT,
    ct.PRIMARY_INVESTIGATOR,
    ct.SPONSOR,
    ct.TRIAL_STATUS,
    ct.PRIMARY_OUTCOME,
    ct.BUDGET AS TRIAL_BUDGET,
    
    -- Device Family Info
    df.DEVICE_FAMILY_ID,
    df.FAMILY_NAME,
    df.DEVICE_CATEGORY,
    df.REGULATORY_CLASS
FROM
    SF_EDW_DB.CURATED.DIM_CLINICAL_TRIALS AS ct
LEFT JOIN
    SF_EDW_DB.CURATED.DIM_DEVICE_FAMILIES AS df
    ON ct.DEVICE_FAMILY_ID = df.DEVICE_FAMILY_ID;

CREATE OR REPLACE VIEW SF_EDW_DB.CURATED.VW_TRIAL_PARTICIPANT_DETAILS AS
SELECT
    -- Participant Info
    tp.PARTICIPANT_ID,
    tp.ENROLLMENT_DATE,
    tp.COMPLETION_DATE,
    tp.TREATMENT_ARM,
    tp.DROPOUT,
    tp.DROPOUT_REASON,
    tp.PRIMARY_ENDPOINT_MET,
    tp.ADVERSE_EVENTS_COUNT,
    tp.FOLLOW_UP_MONTHS,
    
    -- Patient Info
    p.PATIENT_ID,
    p.MRN,
    
    -- Trial Info (from VW_CLINICAL_TRIAL_DETAILS)
    ctd.TRIAL_ID,
    ctd.NCT_NUMBER,
    ctd.TRIAL_NAME,
    ctd.TRIAL_STATUS,
    ctd.SPONSOR,
    ctd.FAMILY_NAME AS DEVICE_FAMILY_NAME,
    ctd.DEVICE_CATEGORY
    
FROM
    SF_EDW_DB.CURATED.FACT_TRIAL_PARTICIPANTS AS tp
LEFT JOIN
    SF_EDW_DB.CURATED.DIM_PATIENTS AS p
    ON tp.PATIENT_ID = p.PATIENT_ID
LEFT JOIN
    SF_EDW_DB.CURATED.VW_CLINICAL_TRIAL_DETAILS AS ctd
    ON tp.TRIAL_ID = ctd.TRIAL_ID;


