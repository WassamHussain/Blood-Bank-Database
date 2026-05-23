-- ============================================================
-- BLOOD BANK MANAGEMENT SYSTEM
-- Database: SQL Server Management Studio
-- Based on: Chen Notation ERD
-- ============================================================

-- Create and use database
CREATE DATABASE BloodBankDB;
GO
USE BloodBankDB;
GO

-- ============================================================
-- TABLE 1: DONORS (Strong Entity)
-- Attributes: donor_id(PK), first_name, last_name, gender,
--             date_of_birth, age(derived), blood_group, phone,
--             email, street, city, country(composite address),
--             last_donation_date, eligibility_status,
--             total_donations(derived)
-- ============================================================
CREATE TABLE DONORS (
    donor_id           INT           IDENTITY(1,1)   PRIMARY KEY,
    first_name         VARCHAR(50)   NOT NULL,
    last_name          VARCHAR(50)   NOT NULL,
    gender             VARCHAR(10)   NOT NULL,
    date_of_birth      DATE          NOT NULL,

    -- age is a DERIVED attribute (computed from date_of_birth)
    age AS (DATEDIFF(YEAR, date_of_birth, GETDATE())),

    blood_group        VARCHAR(5)    NOT NULL,
    phone              VARCHAR(15)   NOT NULL,
    email              VARCHAR(100)  NOT NULL UNIQUE,
    street             VARCHAR(100)  NOT NULL,
    city               VARCHAR(50)   NOT NULL,
    country            VARCHAR(50)   NOT NULL,
    last_donation_date DATE          NULL,
    eligibility_status VARCHAR(20)   NOT NULL DEFAULT 'Eligible',

    -- total_donations removed from here (implemented as VIEW below)

    CONSTRAINT chk_donor_blood_group
        CHECK (blood_group IN ('A+','A-','B+','B-','AB+','AB-','O+','O-')),
    CONSTRAINT chk_donor_gender
        CHECK (gender IN ('Male','Female','Other')),
    CONSTRAINT chk_donor_eligibility
        CHECK (eligibility_status IN ('Eligible','Not Eligible'))
);
GO

-- ============================================================
-- TABLE 2: HOSPITALS (Strong Entity)
-- Attributes: hospital_id(PK), hospital_name, contact_person,
--             phone, email, street, city, country(composite),
--             license_number
-- ============================================================
CREATE TABLE HOSPITALS (
    hospital_id       INT           IDENTITY(1,1)   PRIMARY KEY,
    hospital_name     VARCHAR(100)  NOT NULL,
    contact_person    VARCHAR(100)  NOT NULL,
    phone             VARCHAR(15)   NOT NULL,
    email             VARCHAR(100)  NOT NULL,

    -- address is COMPOSITE: broken into street, city, country
    street            VARCHAR(100)  NOT NULL,
    city              VARCHAR(50)   NOT NULL,
    country           VARCHAR(50)   NOT NULL,

    -- UNIQUE constraint on license_number
    license_number    VARCHAR(50)   NOT NULL UNIQUE,

    CONSTRAINT chk_hospital_email
        CHECK (email LIKE '%@%.%')
);
GO

-- ============================================================
-- TABLE 3: BLOOD_DONATIONS (Weak Entity — depends on DONORS)
-- Attributes: donation_id(PK), donor_id(FK), donation_date,
--             quantity_ml, hemoglobin_level, blood_pressure,
--             screening_status, remarks
-- ============================================================
CREATE TABLE BLOOD_DONATIONS (
    donation_id       INT           IDENTITY(1,1)   PRIMARY KEY,

    -- FK to DONORS (parent entity)
    donor_id          INT           NOT NULL,

    donation_date     DATE          NOT NULL,

    -- CHECK: quantity must be positive
    quantity_ml       INT           NOT NULL,
    hemoglobin_level  DECIMAL(4,1)  NOT NULL,
    blood_pressure    VARCHAR(10)   NOT NULL,
    screening_status  VARCHAR(10)   NOT NULL,
    remarks           TEXT          NULL,

    -- FOREIGN KEY with ON DELETE CASCADE
    CONSTRAINT fk_donation_donor
        FOREIGN KEY (donor_id) REFERENCES DONORS(donor_id)
        ON DELETE CASCADE ON UPDATE CASCADE,

    -- CHECK constraints
    CONSTRAINT chk_donation_quantity
        CHECK (quantity_ml > 0),
    CONSTRAINT chk_screening_status
        CHECK (screening_status IN ('Passed','Failed'))
);
GO

-- total_donations is a DERIVED attribute
-- implemented as VIEW because SQL Server does not
-- allow subqueries inside computed columns
CREATE VIEW DONOR_TOTAL_DONATIONS AS
SELECT
    d.donor_id,
    d.first_name,
    d.last_name,
    d.blood_group,
    d.eligibility_status,
    COUNT(bd.donation_id) AS total_donations
FROM DONORS d
LEFT JOIN BLOOD_DONATIONS bd
    ON d.donor_id = bd.donor_id
GROUP BY
    d.donor_id,
    d.first_name,
    d.last_name,
    d.blood_group,
    d.eligibility_status;
GO

-- ============================================================
-- TABLE 4: BLOOD_UNITS (Weak Entity — depends on BLOOD_DONATIONS)
-- Attributes: unit_id(PK), donation_id(FK), blood_group,
--             component_type(simple - single value), 
--             collection_date, expiry_date, status
-- ============================================================
CREATE TABLE BLOOD_UNITS (
    unit_id           INT           IDENTITY(1,1)   PRIMARY KEY,

    -- FK to BLOOD_DONATIONS (parent entity)
    donation_id       INT           NOT NULL,

    blood_group       VARCHAR(5)    NOT NULL,

    -- component_type is a SIMPLE (single value) attribute
    component_type    VARCHAR(20)   NOT NULL,

    collection_date   DATE          NOT NULL,
    expiry_date       DATE          NOT NULL,
    status            VARCHAR(20)   NOT NULL DEFAULT 'Available',

    -- FOREIGN KEY with ON DELETE CASCADE
    CONSTRAINT fk_unit_donation
        FOREIGN KEY (donation_id) REFERENCES BLOOD_DONATIONS(donation_id)
        ON DELETE CASCADE ON UPDATE CASCADE,

    -- CHECK constraints
    CONSTRAINT chk_unit_blood_group
        CHECK (blood_group IN ('A+','A-','B+','B-','AB+','AB-','O+','O-')),
    CONSTRAINT chk_unit_component_type
        CHECK (component_type IN ('Whole','Plasma','Platelets','RBC')),
    CONSTRAINT chk_unit_status
        CHECK (status IN ('Available','Reserved','Issued','Expired','Discarded')),

    -- expiry date must be after collection date
    CONSTRAINT chk_unit_expiry
        CHECK (expiry_date > collection_date)
);
GO

-- ============================================================
-- TABLE 5: BLOOD_REQUESTS (Weak Entity — depends on HOSPITALS)
-- Attributes: request_id(PK), hospital_id(FK), request_date,
--             blood_group, component_type, quantity_units,
--             urgency_level, request_status
-- ============================================================
CREATE TABLE BLOOD_REQUESTS (
    request_id        INT           IDENTITY(1,1)   PRIMARY KEY,

    -- FK to HOSPITALS (parent entity)
    hospital_id       INT           NOT NULL,

    request_date      DATE          NOT NULL DEFAULT CAST(GETDATE() AS DATE),
    blood_group       VARCHAR(5)    NOT NULL,
    component_type    VARCHAR(20)   NOT NULL,

    -- CHECK: quantity must be positive
    quantity_units    INT           NOT NULL,
    urgency_level     VARCHAR(20)   NOT NULL,
    request_status    VARCHAR(20)   NOT NULL DEFAULT 'Pending',

    -- FOREIGN KEY with ON DELETE CASCADE
    CONSTRAINT fk_request_hospital
        FOREIGN KEY (hospital_id) REFERENCES HOSPITALS(hospital_id)
        ON DELETE CASCADE ON UPDATE CASCADE,

    -- CHECK constraints
    CONSTRAINT chk_request_blood_group
        CHECK (blood_group IN ('A+','A-','B+','B-','AB+','AB-','O+','O-')),
    CONSTRAINT chk_request_component_type
        CHECK (component_type IN ('Whole','Plasma','Platelets','RBC')),
    CONSTRAINT chk_request_quantity
        CHECK (quantity_units > 0),
    CONSTRAINT chk_request_urgency
        CHECK (urgency_level IN ('Normal','Urgent','Emergency')),
    CONSTRAINT chk_request_status
        CHECK (request_status IN ('Pending','Approved','Rejected','Completed'))
);
GO

-- ============================================================
-- TABLE 6: BLOOD_ISSUES (Weak Entity — depends on REQUESTS + UNITS)
-- Attributes: issue_id(PK), request_id(FK), unit_id(FK),
--             issue_date, issued_by, status
-- ============================================================
CREATE TABLE BLOOD_ISSUES (
    issue_id          INT           IDENTITY(1,1)   PRIMARY KEY,

    -- FK to BLOOD_REQUESTS
    request_id        INT           NOT NULL,

    -- FK to BLOOD_UNITS (1:1 — one unit issued once only)
    unit_id           INT           NOT NULL UNIQUE,

    issue_date        DATE          NOT NULL DEFAULT CAST(GETDATE() AS DATE),
    issued_by         VARCHAR(100)  NOT NULL,
    status            VARCHAR(20)   NOT NULL DEFAULT 'Issued',

    -- FOREIGN KEY constraints
    CONSTRAINT fk_issue_request
        FOREIGN KEY (request_id) REFERENCES BLOOD_REQUESTS(request_id),
    CONSTRAINT fk_issue_unit
        FOREIGN KEY (unit_id) REFERENCES BLOOD_UNITS(unit_id),

    -- CHECK constraint
    CONSTRAINT chk_issue_status
        CHECK (status IN ('Issued','Returned','Used'))
);
GO

-- ============================================================
-- TABLE 7: DISCARDED_UNITS (Weak Entity — depends on BLOOD_UNITS)
-- Attributes: discard_id(PK), unit_id(FK), discard_date, reason
-- ============================================================
CREATE TABLE DISCARDED_UNITS (
    discard_id        INT           IDENTITY(1,1)   PRIMARY KEY,

    -- FK to BLOOD_UNITS (1:1 — one unit discarded once only)
    unit_id           INT           NOT NULL UNIQUE,

    discard_date      DATE          NOT NULL DEFAULT CAST(GETDATE() AS DATE),
    reason            VARCHAR(20)   NOT NULL,

    -- FOREIGN KEY constraint
    CONSTRAINT fk_discard_unit
        FOREIGN KEY (unit_id) REFERENCES BLOOD_UNITS(unit_id),

    -- CHECK constraint
    CONSTRAINT chk_discard_reason
        CHECK (reason IN ('Expired','Contaminated','Damaged'))
);
GO


-- ============================================================
-- INSERT RECORDS
-- ============================================================

-- ============================================================
-- INSERT: DONORS (5 records)
-- ============================================================
INSERT INTO DONORS
    (first_name, last_name, gender, date_of_birth, blood_group,
     phone, email, street, city, country,
     last_donation_date, eligibility_status)
VALUES
    ('Ali',     'Khan',     'Male',   '1995-03-15', 'O+',
     '03001234567', 'ali.khan@email.com',
     '12 Gulberg St', 'Lahore',     'Pakistan', '2024-11-01', 'Eligible'),

    ('Sara',    'Ahmed',    'Female', '1998-07-22', 'A+',
     '03211234567', 'sara.ahmed@email.com',
     '45 DHA Phase 5', 'Karachi',   'Pakistan', '2024-09-15', 'Eligible'),

    ('Usman',   'Malik',    'Male',   '1990-11-30', 'B+',
     '03331234567', 'usman.malik@email.com',
     '7 Johar Town',  'Lahore',     'Pakistan', '2025-01-10', 'Not Eligible'),

    ('Ayesha',  'Siddiqui', 'Female', '2000-05-18', 'AB+',
     '03451234567', 'ayesha.sid@email.com',
     '22 F-8 Sector', 'Islamabad',  'Pakistan', NULL,          'Eligible'),

    ('Hassan',  'Raza',     'Male',   '1988-01-25', 'O-',
     '03111234567', 'hassan.raza@email.com',
     '88 Model Town', 'Lahore',     'Pakistan', '2024-12-20', 'Eligible');
GO

-- ============================================================
-- INSERT: HOSPITALS (5 records)
-- ============================================================
INSERT INTO HOSPITALS
    (hospital_name, contact_person, phone, email,
     street, city, country, license_number)
VALUES
    ('Shaukat Khanum Memorial Hospital',
     'Dr. Imran Qureshi', '04235404040',
     'info@shaukatkhanum.org.pk',
     '7A Block R-3', 'Lahore', 'Pakistan', 'LHR-HOSP-001'),

    ('Aga Khan University Hospital',
     'Dr. Nadia Ali', '02134930051',
     'info@aku.edu',
     'Stadium Road', 'Karachi', 'Pakistan', 'KHI-HOSP-002'),

    ('Pakistan Institute of Medical Sciences',
     'Dr. Khalid Mehmood', '05190345001',
     'pims@health.gov.pk',
     'G-8/3 Mauve Area', 'Islamabad', 'Pakistan', 'ISB-HOSP-003'),

    ('Services Hospital',
     'Dr. Farhan Siddiqui', '04299201040',
     'services.hospital@punjab.gov.pk',
     'Jail Road', 'Lahore', 'Pakistan', 'LHR-HOSP-004'),

    ('Jinnah Hospital',
     'Dr. Sana Tariq', '04299200600',
     'jinnah.hospital@punjab.gov.pk',
     'Jail Road', 'Lahore', 'Pakistan', 'LHR-HOSP-005');
GO

-- ============================================================
-- INSERT: BLOOD_DONATIONS (5 records)
-- ============================================================
INSERT INTO BLOOD_DONATIONS
    (donor_id, donation_date, quantity_ml,
     hemoglobin_level, blood_pressure, screening_status, remarks)
VALUES
    (1, '2024-11-01', 450, 14.5, '120/80', 'Passed', 'Healthy donor'),
    (2, '2024-09-15', 450, 13.2, '110/70', 'Passed', 'No issues'),
    (3, '2025-01-10', 450, 11.8, '130/85', 'Failed', 'Low hemoglobin'),
    (4, '2025-02-20', 450, 14.0, '118/76', 'Passed', 'First time donor'),
    (5, '2024-12-20', 450, 15.1, '125/82', 'Passed', 'Regular donor');
GO

-- ============================================================
-- INSERT: BLOOD_UNITS (5 records)
-- ============================================================
INSERT INTO BLOOD_UNITS
    (donation_id, blood_group, component_type,
     collection_date, expiry_date, status)
VALUES
    (1, 'O+',  'RBC',      '2024-11-01', '2025-02-01', 'Available'),
    (2, 'A+',  'Plasma',   '2024-09-15', '2025-03-15', 'Available'),
    (4, 'AB+', 'Platelets','2025-02-20', '2025-03-01', 'Available'),
    (5, 'O-',  'Whole',    '2024-12-20', '2025-01-20', 'Expired'),
    (1, 'O+',  'Plasma',   '2024-11-01', '2025-05-01', 'Available');
GO

-- ============================================================
-- INSERT: BLOOD_REQUESTS (5 records)
-- ============================================================
INSERT INTO BLOOD_REQUESTS
    (hospital_id, request_date, blood_group, component_type,
     quantity_units, urgency_level, request_status)
VALUES
    (1, '2025-01-05', 'O+',  'RBC',       3, 'Emergency', 'Completed'),
    (2, '2025-01-10', 'A+',  'Plasma',    2, 'Urgent',    'Approved'),
    (3, '2025-02-01', 'AB+', 'Platelets', 1, 'Normal',    'Pending'),
    (4, '2025-02-15', 'O-',  'Whole',     2, 'Emergency', 'Rejected'),
    (5, '2025-03-01', 'O+',  'Plasma',    1, 'Normal',    'Approved');
GO

-- ============================================================
-- INSERT: BLOOD_ISSUES (5 records)
-- ============================================================
INSERT INTO BLOOD_ISSUES
    (request_id, unit_id, issue_date, issued_by, status)
VALUES
    (1, 1, '2025-01-05', 'Dr. Salman Arif',   'Issued'),
    (2, 2, '2025-01-11', 'Dr. Nadia Hussain', 'Issued'),
    (3, 3, '2025-02-02', 'Dr. Tariq Mehmood', 'Used'),
    (5, 5, '2025-03-02', 'Dr. Ayesha Farooq', 'Issued'),
    (4, 4, '2025-02-16', 'Dr. Kamran Shah',   'Used');
GO
-- ============================================================
-- INSERT: DISCARDED_UNITS (5 records)
-- ============================================================

-- First update unit 4 status to Expired so discard makes sense
UPDATE BLOOD_UNITS SET status = 'Discarded' WHERE unit_id = 4;
GO

INSERT INTO DISCARDED_UNITS
    (unit_id, discard_date, reason)
VALUES
    (4, '2025-01-21', 'Expired');
GO

-- Insert 4 more units to discard
INSERT INTO BLOOD_UNITS
    (donation_id, blood_group, component_type,
     collection_date, expiry_date, status)
VALUES
    (1, 'O+',  'RBC',    '2024-10-01', '2025-01-01', 'Discarded'),
    (2, 'A+',  'Plasma', '2024-08-01', '2024-11-01', 'Discarded'),
    (5, 'O-',  'Whole',  '2024-11-01', '2024-12-01', 'Discarded'),
    (4, 'AB+', 'RBC',    '2025-01-01', '2025-02-01', 'Discarded');
GO

INSERT INTO DISCARDED_UNITS
    (unit_id, discard_date, reason)
VALUES
    (6, '2025-01-02', 'Expired'),
    (7, '2024-11-02', 'Contaminated'),
    (8, '2024-12-02', 'Damaged'),
    (9, '2025-02-02', 'Expired');
GO


-- ============================================================
-- VERIFY ALL TABLES
-- ============================================================
SELECT * FROM DONORS;
SELECT * FROM HOSPITALS;
SELECT * FROM BLOOD_DONATIONS;
SELECT * FROM BLOOD_UNITS;
SELECT * FROM BLOOD_REQUESTS;
SELECT * FROM BLOOD_ISSUES;
SELECT * FROM DISCARDED_UNITS;
GO

-- ============================================================
-- VIEWS
-- ============================================================

-- VIEW 1: Available Blood Stock by Blood Group and Component
CREATE VIEW vw_AvailableBloodStock AS
SELECT
    bu.blood_group,
    bu.component_type,
    COUNT(bu.unit_id)          AS total_units,
    MIN(bu.expiry_date)        AS nearest_expiry
FROM BLOOD_UNITS bu
WHERE bu.status = 'Available'
  AND bu.expiry_date >= CAST(GETDATE() AS DATE)
GROUP BY bu.blood_group, bu.component_type;
GO

UPDATE BLOOD_UNITS 
SET expiry_date = '2026-12-31'
WHERE unit_id = 1;

-- VIEW 2: Donor Donation History
CREATE VIEW vw_DonorDonationHistory AS
SELECT
    d.donor_id,
    d.first_name + ' ' + d.last_name   AS donor_name,
    d.blood_group,
    d.phone,
    bd.donation_id,
    bd.donation_date,
    bd.quantity_ml,
    bd.screening_status
FROM DONORS d
JOIN BLOOD_DONATIONS bd ON d.donor_id = bd.donor_id;
GO

-- VIEW 3: Pending Hospital Blood Requests
CREATE VIEW vw_PendingBloodRequests AS
SELECT
    br.request_id,
    h.hospital_name,
    h.phone                              AS hospital_phone,
    br.blood_group,
    br.component_type,
    br.quantity_units,
    br.urgency_level,
    br.request_date,
    DATEDIFF(DAY, br.request_date, GETDATE()) AS days_waiting
FROM BLOOD_REQUESTS br
JOIN HOSPITALS h ON br.hospital_id = h.hospital_id
WHERE br.request_status = 'Pending';
GO

-- VIEW 4: Blood Issuance Report
CREATE VIEW vw_BloodIssuanceReport AS
SELECT
    bi.issue_id,
    bi.issue_date,
    bi.issued_by,
    h.hospital_name,
    bu.blood_group,
    bu.component_type,
    bu.unit_id,
    br.request_id,
    br.quantity_units
FROM BLOOD_ISSUES bi
JOIN BLOOD_UNITS    bu ON bi.unit_id    = bu.unit_id
JOIN BLOOD_REQUESTS br ON bi.request_id = br.request_id
JOIN HOSPITALS      h  ON br.hospital_id = h.hospital_id;
GO

-- VIEW 5: Discarded Units Summary
CREATE VIEW vw_DiscardedUnitsSummary AS
SELECT
    du.discard_id,
    du.discard_date,
    du.reason,
    bu.unit_id,
    bu.blood_group,
    bu.component_type,
    bu.expiry_date,
    d.first_name + ' ' + d.last_name    AS donor_name
FROM DISCARDED_UNITS du
JOIN BLOOD_UNITS     bu ON du.unit_id     = bu.unit_id
JOIN BLOOD_DONATIONS bd ON bu.donation_id = bd.donation_id
JOIN DONORS          d  ON bd.donor_id    = d.donor_id;
GO

SELECT * FROM vw_AvailableBloodStock;
SELECT * FROM vw_DonorDonationHistory;
SELECT * FROM vw_PendingBloodRequests;
SELECT * FROM vw_BloodIssuanceReport;
SELECT * FROM vw_DiscardedUnitsSummary;

-- ============================================================
-- Procedures (5)
-- ============================================================



-- ============================================================
-- PROCEDURE 1: Get All Eligible Donors
-- Returns all donors who are currently eligible to donate.
-- Usage: EXEC usp_GetEligibleDonors
-- ============================================================
CREATE PROCEDURE usp_GetEligibleDonors
AS
BEGIN
    SELECT donor_id, first_name, last_name, blood_group, phone, city
    FROM DONORS
    WHERE eligibility_status = 'Eligible';
END;
GO


-- ============================================================
-- PROCEDURE 2: Get Available Blood Units by Blood Group
-- Returns all available units for a given blood group.
-- Usage: EXEC usp_GetAvailableUnits 'O+'
-- ============================================================
CREATE PROCEDURE usp_GetAvailableUnits
    @blood_group VARCHAR(5)
AS
BEGIN
    SELECT unit_id, blood_group, component_type, collection_date, expiry_date
    FROM BLOOD_UNITS
    WHERE blood_group = @blood_group
      AND status = 'Available';
END;
GO


-- ============================================================
-- PROCEDURE 3: Get Pending Requests
-- Returns all blood requests that are still pending.
-- Usage: EXEC usp_GetPendingRequests
-- ============================================================
CREATE PROCEDURE usp_GetPendingRequests
AS
BEGIN
    SELECT
        br.request_id,
        h.hospital_name,
        br.blood_group,
        br.component_type,
        br.quantity_units,
        br.urgency_level,
        br.request_date
    FROM BLOOD_REQUESTS br
    JOIN HOSPITALS h ON br.hospital_id = h.hospital_id
    WHERE br.request_status = 'Pending';
END;
GO


-- ============================================================
-- PROCEDURE 4: Update Donor Eligibility
-- Manually sets a donor's eligibility status.
-- Usage: EXEC usp_UpdateDonorEligibility 3, 'Eligible'
-- ============================================================
CREATE PROCEDURE usp_UpdateDonorEligibility
    @donor_id          INT,
    @eligibility_status VARCHAR(20)
AS
BEGIN
    UPDATE DONORS
    SET eligibility_status = @eligibility_status
    WHERE donor_id = @donor_id;

    PRINT 'Donor eligibility updated successfully.';
END;
GO


-- ============================================================
-- PROCEDURE 5: Get Donation History of a Donor
-- Returns all donations made by a specific donor.
-- Usage: EXEC usp_GetDonorHistory 1
-- ============================================================
CREATE PROCEDURE usp_GetDonorHistory
    @donor_id INT
AS
BEGIN
    SELECT
        bd.donation_id,
        d.first_name + ' ' + d.last_name AS donor_name,
        bd.donation_date,
        bd.quantity_ml,
        bd.screening_status,
        bd.remarks
    FROM BLOOD_DONATIONS bd
    JOIN DONORS d ON bd.donor_id = d.donor_id
    WHERE bd.donor_id = @donor_id;
END;
GO


-- ============================================================
-- TEST CALLS
-- ============================================================

EXEC usp_GetEligibleDonors;
EXEC usp_GetAvailableUnits 'O+';
EXEC usp_GetPendingRequests;
EXEC usp_UpdateDonorEligibility 3, 'Eligible';
EXEC usp_GetDonorHistory 1;



-- TRIGGER 1: Set unit status to 'Issued' when a blood issue is recorded
CREATE TRIGGER trg_MarkUnitIssued
ON BLOOD_ISSUES
AFTER INSERT
AS
BEGIN
    UPDATE BLOOD_UNITS
    SET status = 'Issued'
    WHERE unit_id IN (SELECT unit_id FROM inserted);
END;
GO
 
-- TRIGGER 2: Set unit status to 'Discarded' when a discard is recorded
CREATE TRIGGER trg_MarkUnitDiscarded
ON DISCARDED_UNITS
AFTER INSERT
AS
BEGIN
    UPDATE BLOOD_UNITS
    SET status = 'Discarded'
    WHERE unit_id IN (SELECT unit_id FROM inserted);
END;
GO
 
-- TRIGGER 3: Update donor's last donation date after a new donation
CREATE TRIGGER trg_UpdateLastDonation
ON BLOOD_DONATIONS
AFTER INSERT
AS
BEGIN
    UPDATE DONORS
    SET last_donation_date = (SELECT donation_date FROM inserted)
    WHERE donor_id IN (SELECT donor_id FROM inserted);
END;
GO
 
-- TRIGGER 4: Mark donor as Not Eligible if their screening failed
CREATE TRIGGER trg_FailedScreening
ON BLOOD_DONATIONS
AFTER INSERT
AS
BEGIN
    UPDATE DONORS
    SET eligibility_status = 'Not Eligible'
    WHERE donor_id IN (SELECT donor_id FROM inserted WHERE screening_status = 'Failed');
END;
GO
 
-- TRIGGER 5: Mark request as Completed when a blood issue is recorded
CREATE TRIGGER trg_CompleteRequest
ON BLOOD_ISSUES
AFTER INSERT
AS
BEGIN
    UPDATE BLOOD_REQUESTS
    SET request_status = 'Completed'
    WHERE request_id IN (SELECT request_id FROM inserted);
END;
GO

BEGIN TRANSACTION;

INSERT INTO BLOOD_DONATIONS (donor_id, donation_date, quantity_ml, hemoglobin_level, blood_pressure, screening_status)
VALUES (1, GETDATE(), 450, 13.5, '120/80', 'Failed');

SELECT first_name, eligibility_status FROM DONORS WHERE donor_id = 1;

ROLLBACK;