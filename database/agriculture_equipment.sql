-- =========================================================
-- AGRICULTURE EQUIPMENT SHARING DATABASE
-- =========================================================


-- =========================================================
-- 1. CREATE DATABASE
-- =========================================================

CREATE DATABASE IF NOT EXISTS agriculture_equipment_db;

USE agriculture_equipment_db;


-- =========================================================
-- 2. DROP EXISTING TABLES
-- =========================================================

SET FOREIGN_KEY_CHECKS = 0;

DROP TABLE IF EXISTS notifications;
DROP TABLE IF EXISTS reviews;
DROP TABLE IF EXISTS bookings;
DROP TABLE IF EXISTS equipment;
DROP TABLE IF EXISTS users;

SET FOREIGN_KEY_CHECKS = 1;


-- =========================================================
-- 3. CREATE USERS TABLE
-- =========================================================

CREATE TABLE users (
    id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    phone VARCHAR(20),
    role ENUM('farmer', 'owner') NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);


-- =========================================================
-- 4. CREATE EQUIPMENT TABLE
-- =========================================================

CREATE TABLE equipment (
    id INT AUTO_INCREMENT PRIMARY KEY,
    owner_id INT NOT NULL,
    name VARCHAR(100) NOT NULL,
    type VARCHAR(100) NOT NULL,
    description TEXT,
    price_per_day DECIMAL(10, 2) NOT NULL,
    location VARCHAR(255),
    province VARCHAR(100),
    district VARCHAR(100),
    municipality VARCHAR(150),
    latitude DECIMAL(10, 8),
    longitude DECIMAL(11, 8),
    image_url VARCHAR(255),
    status ENUM('available', 'unavailable') DEFAULT 'available',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (owner_id)
        REFERENCES users(id)
        ON DELETE CASCADE
);


-- =========================================================
-- 5. CREATE BOOKINGS TABLE
-- =========================================================

CREATE TABLE bookings (
    id INT AUTO_INCREMENT PRIMARY KEY,
    equipment_id INT NOT NULL,
    farmer_id INT NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    total_price DECIMAL(10, 2) NOT NULL,
    status ENUM(
        'pending',
        'confirmed',
        'cancelled',
        'completed'
    ) DEFAULT 'pending',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (equipment_id)
        REFERENCES equipment(id)
        ON DELETE CASCADE,

    FOREIGN KEY (farmer_id)
        REFERENCES users(id)
        ON DELETE CASCADE
);


-- =========================================================
-- 6. CREATE REVIEWS TABLE
-- =========================================================

CREATE TABLE reviews (
    id INT AUTO_INCREMENT PRIMARY KEY,
    equipment_id INT NOT NULL,
    farmer_id INT NOT NULL,
    rating INT NOT NULL,
    comment VARCHAR(500),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (equipment_id)
        REFERENCES equipment(id)
        ON DELETE CASCADE,

    FOREIGN KEY (farmer_id)
        REFERENCES users(id)
        ON DELETE CASCADE
);


-- =========================================================
-- 7. CREATE NOTIFICATIONS TABLE
-- =========================================================

CREATE TABLE notifications (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    title VARCHAR(255) NOT NULL,
    message TEXT NOT NULL,
    type VARCHAR(50) DEFAULT 'general',
    is_read TINYINT(1) DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE CASCADE
);


-- =========================================================
-- 8. INSERT DEMO USERS
-- =========================================================
-- Demo password: 123456


INSERT INTO users (
    name,
    email,
    password,
    phone,
    role
)
VALUES
(
    'Ram',
    'ram@gmail.com',
    '$2b$10$htF44w7E99p38tci5BMy6O1lfB7gyJhcS5Az7G3ZC8e69TNklIL/S',
    '9800000000',
    'farmer'
),
(
    'Equipment Owner',
    'owner@gmail.com',
    '$2b$10$htF44w7E99p38tci5BMy6O1lfB7gyJhcS5Az7G3ZC8e69TNklIL/S',
    '9811111111',
    'owner'
),
(
    'Hari Gurung',
    'hari@gmail.com',
    '$2b$10$htF44w7E99p38tci5BMy6O1lfB7gyJhcS5Az7G3ZC8e69TNklIL/S',
    '9800000002',
    'owner'
);


-- =========================================================
-- 9. INSERT DEMO EQUIPMENT
-- =========================================================

INSERT INTO equipment (
    owner_id,
    name,
    type,
    description,
    price_per_day,
    location,
    province,
    district,
    municipality
)
VALUES
(
    2,
    'Tractor',
    'Tractor',
    'Good condition tractor for farming',
    2500,
    'Kalanki, Kathmandu',
    'Bagmati',
    'Kathmandu',
    'Kathmandu Metropolitan City'
),
(
    2,
    'Power Tiller',
    'Tiller',
    'Suitable for small and medium farms',
    1500,
    'Dhading',
    'Bagmati',
    'Dhading',
    'Nilkantha Municipality'
),
(
    3,
    'Rice Transplanter',
    'Rice Transplanter',
    'Useful for fast rice plantation',
    2000,
    'Jhapa',
    'Koshi',
    'Jhapa',
    'Birtamod Municipality'
),
(
    3,
    'Combine Harvester',
    'Harvester',
    'Suitable for harvesting large fields',
    4000,
    'Biratnagar',
    'Koshi',
    'Morang',
    'Biratnagar Metropolitan City'
),
(
    2,
    'Mini Tiller',
    'Tiller',
    'Compact machine for small farms',
    1200,
    'Chitwan',
    'Bagmati',
    'Chitwan',
    'Bharatpur Metropolitan City'
),
(
    3,
    'Water Pump',
    'Water Pump',
    'Agricultural water pumping equipment',
    1000,
    'Pokhara',
    'Gandaki',
    'Kaski',
    'Pokhara Metropolitan City'
);


-- =========================================================
-- 10. INSERT DEMO NOTIFICATIONS
-- =========================================================

INSERT INTO notifications (
    user_id,
    title,
    message,
    type
)
VALUES
(
    1,
    'Welcome!',
    'Welcome to Agriculture Equipment Sharing App.',
    'general'
),
(
    2,
    'Welcome!',
    'You can start adding your agricultural equipment.',
    'general'
);


-- =========================================================
-- DATABASE SETUP COMPLETED
-- =========================================================