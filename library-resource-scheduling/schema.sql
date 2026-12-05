-- Serialize first-boot schema setup when both ASG instances start together.
SELECT pg_advisory_lock(782341);

-- PostgreSQL schema for library-resource-scheduling.
CREATE TABLE IF NOT EXISTS users (
  id SERIAL PRIMARY KEY,
  name VARCHAR(100) NOT NULL,
  email VARCHAR(150) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  id_number VARCHAR(20),
  faculty VARCHAR(150),
  date_of_birth DATE,
  is_admin SMALLINT NOT NULL DEFAULT 0 CHECK (is_admin IN (0,1)),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
INSERT INTO users (name, email, password_hash, is_admin) VALUES
('Admin', 'admin@example.com', '$2y$10$HI3gLmyD4OGmfNLAGUIL8.eBhhKu5nzL7wTDws.6mUNO9V44kyM5q', 1) ON CONFLICT DO NOTHING;

CREATE TABLE IF NOT EXISTS rooms (
  id SERIAL PRIMARY KEY,
  room_name VARCHAR(100) NOT NULL,
  location VARCHAR(100) NOT NULL,
  capacity INT NOT NULL DEFAULT 1,
  image_url VARCHAR(500)
);
INSERT INTO rooms (room_name, location, capacity, image_url) VALUES
('Discussion Room 1', 'Library, Level 2', 5, '/uploads/sample-room1.jpg'),
('Discussion Room 2', 'Library, Level 2', 10, '/uploads/sample-room2.jpg'),
('Discussion Room 3', 'Library, Level 3', 4, '/uploads/sample-room3.jpg'),
('Discussion Room 4', 'Library, Level 3', 12, '/uploads/sample-room4.jpg') ON CONFLICT DO NOTHING;

CREATE TABLE IF NOT EXISTS bookings (
  id SERIAL PRIMARY KEY,
  user_id INT NOT NULL REFERENCES users(id),
  room_id INT NOT NULL REFERENCES rooms(id),
  booking_date DATE NOT NULL,
  time_slot VARCHAR(20) NOT NULL,
  purpose VARCHAR(150) NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','confirmed','done')),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT unique_slot UNIQUE (room_id, booking_date, time_slot)
);

CREATE TABLE IF NOT EXISTS equipment (
  id SERIAL PRIMARY KEY,
  equipment_name VARCHAR(100) NOT NULL,
  category VARCHAR(100) NOT NULL,
  description VARCHAR(255),
  total_units INT NOT NULL DEFAULT 1,
  image_url VARCHAR(500)
);
INSERT INTO equipment (equipment_name, category, description, total_units, image_url) VALUES
('Dell Latitude Laptop', 'Computing', 'Windows laptop with charger, loaned for on-campus use.', 10, '/uploads/sample-equipment-laptop.jpg'),
('Portable Projector', 'AV Equipment', 'Mini projector for group presentations and study room use.', 4, '/uploads/sample-equipment-projector.jpg'),
('Scientific Calculator', 'Academic Tools', 'Casio scientific/graphing calculator for exams and tutorials.', 15, '/uploads/sample-equipment-calculator.jpg'),
('HDMI Adapter Kit', 'Computing', 'HDMI/USB-C adapter kit for connecting laptops to room displays.', 8, '/uploads/sample-equipment-hdmi.jpg') ON CONFLICT DO NOTHING;

CREATE TABLE IF NOT EXISTS equipment_loans (
  id SERIAL PRIMARY KEY,
  user_id INT NOT NULL REFERENCES users(id),
  equipment_id INT NOT NULL REFERENCES equipment(id),
  loan_date DATE NOT NULL,
  time_slot VARCHAR(20) NOT NULL,
  quantity INT NOT NULL DEFAULT 1,
  purpose VARCHAR(150) NOT NULL,
  returned_at TIMESTAMP,
  fine_paid_at TIMESTAMP,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS books (
  id SERIAL PRIMARY KEY,
  title VARCHAR(150) NOT NULL,
  author VARCHAR(150) NOT NULL,
  isbn VARCHAR(20),
  category VARCHAR(100) NOT NULL,
  total_copies INT NOT NULL DEFAULT 1,
  image_url VARCHAR(500)
);
INSERT INTO books (title, author, isbn, category, total_copies, image_url) VALUES
('Clean Code', 'Robert C. Martin', '9780132350884', 'Computer Science', 3, '/uploads/sample-book-cleancode.jpg'),
('Introduction to Algorithms', 'Thomas H. Cormen', '9780262046305', 'Computer Science', 2, '/uploads/sample-book-algorithms.jpg'),
('The Pragmatic Programmer', 'Andrew Hunt', '9780135957059', 'Computer Science', 3, '/uploads/sample-book-pragmatic.jpg'),
('Principles of Accounting', 'Belverd Needles', '9781111530771', 'Accountancy', 4, '/uploads/sample-book-accounting.jpg') ON CONFLICT DO NOTHING;

CREATE TABLE IF NOT EXISTS book_loans (
  id SERIAL PRIMARY KEY,
  user_id INT NOT NULL REFERENCES users(id),
  book_id INT NOT NULL REFERENCES books(id),
  checkout_date DATE NOT NULL,
  due_date DATE NOT NULL,
  returned_at TIMESTAMP,
  fine_paid_at TIMESTAMP,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS testimonials (
  id SERIAL PRIMARY KEY,
  user_id INT NOT NULL REFERENCES users(id),
  room_id INT NOT NULL REFERENCES rooms(id),
  comment TEXT NOT NULL,
  rating SMALLINT NOT NULL DEFAULT 5
);

CREATE TABLE IF NOT EXISTS contact_messages (
  id SERIAL PRIMARY KEY,
  name VARCHAR(100) NOT NULL,
  email VARCHAR(150) NOT NULL,
  subject VARCHAR(150) NOT NULL,
  message TEXT NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS chat_messages (
  id SERIAL PRIMARY KEY,
  user_id INT NOT NULL REFERENCES users(id),
  sender_role VARCHAR(10) NOT NULL CHECK (sender_role IN ('user','admin')),
  sender_id INT NOT NULL REFERENCES users(id),
  message TEXT NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  read_by_user SMALLINT NOT NULL DEFAULT 0 CHECK (read_by_user IN (0,1)),
  read_by_admin SMALLINT NOT NULL DEFAULT 0 CHECK (read_by_admin IN (0,1))
);
CREATE INDEX IF NOT EXISTS idx_user_created ON chat_messages (user_id, created_at);

CREATE TABLE IF NOT EXISTS sessions (
  id VARCHAR(128) PRIMARY KEY,
  data TEXT NOT NULL,
  last_activity INT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_last_activity ON sessions (last_activity);

SELECT pg_advisory_unlock(782341);
