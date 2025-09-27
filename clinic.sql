-- Clinic Booking System
-- File: clinic_db.sql
-- MySQL 8+ recommended (InnoDB, utf8mb4)
-- Contains: CREATE DATABASE, CREATE TABLEs, constraints, sample reference inserts, and a trigger.

-- Safe drop (uncomment if you want to drop existing db)
-- DROP DATABASE IF EXISTS clinic_db;

CREATE DATABASE IF NOT EXISTS clinic_db
  CHARACTER SET = utf8mb4
  COLLATE = utf8mb4_unicode_ci;

USE clinic_db;

-- ------------------------------------------------------------
-- Helper: ensure strict sql modes for data integrity
-- ------------------------------------------------------------
SET SESSION sql_mode = 'STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

-- ------------------------------------------------------------
-- Roles and users (system accounts)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS roles (
  role_id TINYINT UNSIGNED NOT NULL PRIMARY KEY,
  role_name VARCHAR(50) NOT NULL UNIQUE,
  description VARCHAR(255)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS users (
  user_id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  username VARCHAR(100) NOT NULL UNIQUE,
  password_hash CHAR(64) NOT NULL, -- store hashed password (e.g. SHA256/Bcrypt)
  role_id TINYINT UNSIGNED NOT NULL,
  full_name VARCHAR(200) NOT NULL,
  email VARCHAR(150) UNIQUE,
  phone VARCHAR(30),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NULL DEFAULT NULL,
  CONSTRAINT fk_users_role FOREIGN KEY (role_id) REFERENCES roles(role_id)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Clinics (physical locations) and Departments
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS clinics (
  clinic_id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(150) NOT NULL,
  address TEXT,
  city VARCHAR(100),
  phone VARCHAR(30),
  email VARCHAR(150),
  timezone VARCHAR(50) DEFAULT 'UTC',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS departments (
  department_id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  clinic_id SMALLINT UNSIGNED NOT NULL,
  name VARCHAR(120) NOT NULL,
  description VARCHAR(255),
  UNIQUE KEY ux_department_clinic_name (clinic_id, name),
  CONSTRAINT fk_dept_clinic FOREIGN KEY (clinic_id) REFERENCES clinics(clinic_id)
    ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Doctors, specializations, and doctor_services (M:N)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS specializations (
  specialization_id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(120) NOT NULL UNIQUE,
  description VARCHAR(255)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS doctors (
  doctor_id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id INT UNSIGNED NULL, -- optional link to a system user
  clinic_id SMALLINT UNSIGNED NOT NULL,
  department_id SMALLINT UNSIGNED,
  first_name VARCHAR(100) NOT NULL,
  last_name VARCHAR(100) NOT NULL,
  license_number VARCHAR(100) UNIQUE,
  phone VARCHAR(30),
  email VARCHAR(150),
  bio TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_doctor_user FOREIGN KEY (user_id) REFERENCES users(user_id)
    ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT fk_doctor_clinic FOREIGN KEY (clinic_id) REFERENCES clinics(clinic_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_doctor_dept FOREIGN KEY (department_id) REFERENCES departments(department_id)
    ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS doctor_specializations (
  doctor_id INT UNSIGNED NOT NULL,
  specialization_id SMALLINT UNSIGNED NOT NULL,
  PRIMARY KEY (doctor_id, specialization_id),
  CONSTRAINT fk_docspec_doctor FOREIGN KEY (doctor_id) REFERENCES doctors(doctor_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_docspec_spec FOREIGN KEY (specialization_id) REFERENCES specializations(specialization_id)
    ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS services (
  service_id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  clinic_id SMALLINT UNSIGNED NOT NULL,
  name VARCHAR(150) NOT NULL,
  code VARCHAR(50) NOT NULL,
  description TEXT,
  duration_minutes SMALLINT UNSIGNED NOT NULL DEFAULT 30,
  price DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  UNIQUE KEY ux_service_clinic_code (clinic_id, code),
  CONSTRAINT fk_service_clinic FOREIGN KEY (clinic_id) REFERENCES clinics(clinic_id)
    ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Many-to-many: which doctors provide which services
CREATE TABLE IF NOT EXISTS doctor_services (
  doctor_id INT UNSIGNED NOT NULL,
  service_id SMALLINT UNSIGNED NOT NULL,
  PRIMARY KEY (doctor_id, service_id),
  CONSTRAINT fk_ds_doctor FOREIGN KEY (doctor_id) REFERENCES doctors(doctor_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_ds_service FOREIGN KEY (service_id) REFERENCES services(service_id)
    ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Patients and related medical information
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS patients (
  patient_id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  first_name VARCHAR(120) NOT NULL,
  last_name VARCHAR(120) NOT NULL,
  date_of_birth DATE NOT NULL,
  gender ENUM('Male','Female','Other') DEFAULT 'Other',
  primary_phone VARCHAR(30),
  email VARCHAR(150),
  address TEXT,
  emergency_contact_name VARCHAR(200),
  emergency_contact_phone VARCHAR(30),
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NULL DEFAULT NULL
) ENGINE=InnoDB;

-- One-to-one: patient medical record (unique patient_id)
CREATE TABLE IF NOT EXISTS medical_records (
  record_id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  patient_id INT UNSIGNED NOT NULL UNIQUE,
  blood_type ENUM('A+','A-','B+','B-','AB+','AB-','O+','O-') DEFAULT NULL,
  chronic_conditions TEXT,
  notes TEXT,
  last_updated DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_medrec_patient FOREIGN KEY (patient_id) REFERENCES patients(patient_id)
    ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- M:N: patient allergies
CREATE TABLE IF NOT EXISTS allergens (
  allergen_id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(150) NOT NULL UNIQUE,
  description VARCHAR(255)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS patient_allergies (
  patient_id INT UNSIGNED NOT NULL,
  allergen_id SMALLINT UNSIGNED NOT NULL,
  reaction VARCHAR(255),
  severity ENUM('Mild','Moderate','Severe') DEFAULT 'Moderate',
  PRIMARY KEY (patient_id, allergen_id),
  CONSTRAINT fk_pa_patient FOREIGN KEY (patient_id) REFERENCES patients(patient_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_pa_allergen FOREIGN KEY (allergen_id) REFERENCES allergens(allergen_id)
    ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Appointment system (core)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS appointment_statuses (
  status_id TINYINT UNSIGNED NOT NULL PRIMARY KEY,
  status_name VARCHAR(40) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS appointments (
  appointment_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  clinic_id SMALLINT UNSIGNED NOT NULL,
  patient_id INT UNSIGNED NOT NULL,
  doctor_id INT UNSIGNED NOT NULL,
  service_id SMALLINT UNSIGNED NOT NULL,
  scheduled_start DATETIME NOT NULL,
  scheduled_end DATETIME NOT NULL,
  booked_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  status_id TINYINT UNSIGNED NOT NULL DEFAULT 1,
  reason VARCHAR(255),
  notes TEXT,
  is_confirmed BOOLEAN NOT NULL DEFAULT FALSE,
  created_by INT UNSIGNED NULL, -- user who created the appointment
  updated_at DATETIME NULL DEFAULT NULL,
  CONSTRAINT fk_appt_clinic FOREIGN KEY (clinic_id) REFERENCES clinics(clinic_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_appt_patient FOREIGN KEY (patient_id) REFERENCES patients(patient_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_appt_doctor FOREIGN KEY (doctor_id) REFERENCES doctors(doctor_id)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_appt_service FOREIGN KEY (service_id) REFERENCES services(service_id)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_appt_status FOREIGN KEY (status_id) REFERENCES appointment_statuses(status_id)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_appt_created_by FOREIGN KEY (created_by) REFERENCES users(user_id)
    ON DELETE SET NULL ON UPDATE CASCADE,
  CHECK (scheduled_end > scheduled_start)
) ENGINE=InnoDB;

-- For quick conflict checks: an index on doctor and start time
CREATE INDEX idx_appointments_doctor_start ON appointments (doctor_id, scheduled_start);

-- ------------------------------------------------------------
-- Appointment notes and visit records (1:N)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS visit_records (
  visit_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  appointment_id BIGINT UNSIGNED NOT NULL UNIQUE, -- 1:1 mapping: a visit record per appointment (if desired)
  patient_id INT UNSIGNED NOT NULL,
  doctor_id INT UNSIGNED NOT NULL,
  visit_datetime DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  symptoms TEXT,
  diagnosis TEXT,
  clinical_notes TEXT,
  follow_up BOOLEAN NOT NULL DEFAULT FALSE,
  CONSTRAINT fk_visit_appt FOREIGN KEY (appointment_id) REFERENCES appointments(appointment_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_visit_patient FOREIGN KEY (patient_id) REFERENCES patients(patient_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_visit_doctor FOREIGN KEY (doctor_id) REFERENCES doctors(doctor_id)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Prescriptions and medications (1:N & M:N)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS medications (
  medication_id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(200) NOT NULL,
  manufacturer VARCHAR(150),
  ndc_code VARCHAR(50) UNIQUE, -- optional national drug code
  description TEXT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS prescriptions (
  prescription_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  visit_id BIGINT UNSIGNED NOT NULL,
  prescribed_by INT UNSIGNED NOT NULL, -- doctor_id
  prescribed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  notes TEXT,
  CONSTRAINT fk_presc_visit FOREIGN KEY (visit_id) REFERENCES visit_records(visit_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_presc_doctor FOREIGN KEY (prescribed_by) REFERENCES doctors(doctor_id)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS prescription_items (
  prescription_id BIGINT UNSIGNED NOT NULL,
  medication_id INT UNSIGNED NOT NULL,
  dosage VARCHAR(100) NOT NULL,
  frequency VARCHAR(100) NOT NULL,
  duration VARCHAR(100),
  instructions TEXT,
  PRIMARY KEY (prescription_id, medication_id),
  CONSTRAINT fk_pi_prescription FOREIGN KEY (prescription_id) REFERENCES prescriptions(prescription_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_pi_medication FOREIGN KEY (medication_id) REFERENCES medications(medication_id)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Billing: invoices and payments
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS invoices (
  invoice_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  appointment_id BIGINT UNSIGNED NULL,
  patient_id INT UNSIGNED NOT NULL,
  invoice_date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  total_amount DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  is_paid BOOLEAN NOT NULL DEFAULT FALSE,
  paid_at DATETIME NULL,
  created_by INT UNSIGNED NULL,
  CONSTRAINT fk_invoice_appointment FOREIGN KEY (appointment_id) REFERENCES appointments(appointment_id)
    ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT fk_invoice_patient FOREIGN KEY (patient_id) REFERENCES patients(patient_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_invoice_created_by FOREIGN KEY (created_by) REFERENCES users(user_id)
    ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS invoice_lines (
  line_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  invoice_id BIGINT UNSIGNED NOT NULL,
  description VARCHAR(255) NOT NULL,
  unit_price DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  quantity INT UNSIGNED NOT NULL DEFAULT 1,
  line_total AS (unit_price * quantity) STORED,
  CONSTRAINT fk_il_invoice FOREIGN KEY (invoice_id) REFERENCES invoices(invoice_id)
    ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS payments (
  payment_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  invoice_id BIGINT UNSIGNED NOT NULL,
  paid_by INT UNSIGNED NULL,
  amount DECIMAL(10,2) NOT NULL,
  payment_method ENUM('Cash','Card','Insurance','Other') DEFAULT 'Card',
  payment_date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  reference VARCHAR(255),
  CONSTRAINT fk_payment_invoice FOREIGN KEY (invoice_id) REFERENCES invoices(invoice_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_payment_user FOREIGN KEY (paid_by) REFERENCES users(user_id)
    ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Doctor availability slots (for scheduling)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS doctor_availability (
  availability_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  doctor_id INT UNSIGNED NOT NULL,
  clinic_id SMALLINT UNSIGNED NOT NULL,
  day_of_week TINYINT UNSIGNED NOT NULL, -- 0=Sunday .. 6=Saturday
  start_time TIME NOT NULL,
  end_time TIME NOT NULL,
  is_recurring BOOLEAN NOT NULL DEFAULT TRUE,
  CONSTRAINT fk_da_doctor FOREIGN KEY (doctor_id) REFERENCES doctors(doctor_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_da_clinic FOREIGN KEY (clinic_id) REFERENCES clinics(clinic_id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CHECK (end_time > start_time)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Indexes for performance (non-unique)
-- ------------------------------------------------------------
CREATE INDEX idx_patients_name ON patients(last_name, first_name);
CREATE INDEX idx_doctors_name ON doctors(last_name, first_name);
CREATE INDEX idx_invoices_patient_date ON invoices(patient_id, invoice_date);

-- ------------------------------------------------------------
-- Reference data (roles, appointment statuses, sample services)
-- ------------------------------------------------------------
INSERT INTO roles (role_id, role_name, description)
  VALUES (1,'Admin','System administrator'),
         (2,'Receptionist','Handles bookings and front desk'),
         (3,'Doctor','Medical practitioner'),
         (4,'Nurse','Nursing staff'),
         (5,'Billing','Handles payments and invoices')
ON DUPLICATE KEY UPDATE role_name = VALUES(role_name);

INSERT INTO appointment_statuses (status_id, status_name)
  VALUES (1,'Scheduled'),(2,'Completed'),(3,'Cancelled'),(4,'No-Show'),(5,'Rescheduled')
ON DUPLICATE KEY UPDATE status_name = VALUES(status_name);

-- sample clinics, departments, specializations, services
INSERT INTO clinics (clinic_id, name, address, city, phone, email, timezone)
  VALUES (1,'Central Health Clinic','123 Main St','Nairobi','+254700000001','info@centralclinic.example','Africa/Nairobi')
ON DUPLICATE KEY UPDATE name = VALUES(name);

INSERT INTO departments (clinic_id, name, description)
  VALUES (1,'General Medicine','Primary care and internal medicine')
ON DUPLICATE KEY UPDATE description = VALUES(description);

INSERT INTO specializations (name, description)
  VALUES ('General Practitioner','Primary care physician'),
         ('Pediatrics','Child health specialist')
ON DUPLICATE KEY UPDATE description = VALUES(description);

INSERT INTO services (clinic_id, name, code, description, duration_minutes, price)
  VALUES
  (1,'General Consultation','CONS-GEN','Standard consultation with a GP',30, 10.00),
  (1,'Child Consultation','CONS-CHILD','Consultation for children',30, 8.00)
ON DUPLICATE KEY UPDATE description = VALUES(description), price = VALUES(price);

-- ------------------------------------------------------------
-- Trigger: update users.updated_at and appointments.updated_at automatically
-- ------------------------------------------------------------
DELIMITER $$
CREATE TRIGGER trg_users_updated_at
BEFORE UPDATE ON users
FOR EACH ROW
BEGIN
  SET NEW.updated_at = CURRENT_TIMESTAMP;
END$$
CREATE TRIGGER trg_appointments_updated_at
BEFORE UPDATE ON appointments
FOR EACH ROW
BEGIN
  SET NEW.updated_at = CURRENT_TIMESTAMP;
END$$
DELIMITER ;

-- ------------------------------------------------------------
-- Example constraints & business-logic notes (documented in SQL comments)
-- - appointment scheduled_end > scheduled_start enforced by CHECK
-- - medical_records.patient_id UNIQUE enforces 1:1 patient -> medical_record
-- - doctor_services implements many-to-many
-- - doctor_availability is recurring weekly availability
-- - invoices link to appointment optionally
-- ------------------------------------------------------------

-- ------------------------------------------------------------
-- (Optional) Example inserts to test relationships (uncomment to use)
-- ------------------------------------------------------------
/*
-- create sample users and doctors/patients
INSERT INTO users (username, password_hash, role_id, full_name, email)
  VALUES ('admin','<hash>',1,'System Admin','admin@example.com'),
         ('reception','<hash>',2,'Front Desk','reception@example.com');

INSERT INTO doctors (user_id, clinic_id, department_id, first_name, last_name, license_number, email)
  VALUES (NULL,1,1,'James','Mwangi','LIC-001','j.mwangi@clinic.example');

INSERT INTO patients (first_name,last_name,date_of_birth,gender,primary_phone,email)
  VALUES ('Alice','Wanjiru','1990-05-12','Female','+254711000001','alice@example.com');

INSERT INTO doctor_services (doctor_id, service_id)
  SELECT d.doctor_id, s.service_id FROM doctors d JOIN services s WHERE s.code='CONS-GEN' LIMIT 1;

-- create an appointment
INSERT INTO appointments (clinic_id, patient_id, doctor_id, service_id, scheduled_start, scheduled_end, status_id, is_confirmed, created_by)
  VALUES (1,1,1,1,'2025-10-01 09:00:00','2025-10-01 09:30:00',1,TRUE,2);
*/

-- End of script
