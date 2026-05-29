-- ==============================================================================
-- PROYECTO: SISTEMA DE GESTIÓN DE BIBLIOTECA
-- Motor: PostgreSQL
-- Descripción: Script de inicialización de esquema, roles, tablas y datos semilla.
-- ==============================================================================

-- 1. CREACIÓN DE ROLES Y USUARIOS
-- Nota: Ejecutar como superusuario (ej. postgres).

-- Revocar permisos por defecto en el esquema public (Mejor práctica de seguridad)
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON SCHEMA public FROM PUBLIC;

-- Crear roles grupales
DROP ROLE IF EXISTS librarian_role;
CREATE ROLE librarian_role;

DROP ROLE IF EXISTS member_role;
CREATE ROLE member_role;

-- Crear usuarios del sistema y asignarles roles
DROP USER IF EXISTS admin_librarian;
CREATE USER admin_librarian WITH ENCRYPTED PASSWORD 'Librarian_P@ssw0rd!';
GRANT librarian_role TO admin_librarian;

DROP USER IF EXISTS regular_member;
CREATE USER regular_member WITH ENCRYPTED PASSWORD 'Member_P@ssw0rd!';
GRANT member_role TO regular_member;

-- ==============================================================================
-- 2. CREACIÓN DE TABLAS ESTRUCTURALES (Mínimo 4)
-- ==============================================================================

-- Tabla 1: authors (Autores)
CREATE TABLE authors (
    author_id SERIAL PRIMARY KEY,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    birth_date DATE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Tabla 2: books (Libros)
CREATE TABLE books (
    book_id SERIAL PRIMARY KEY,
    title VARCHAR(150) NOT NULL,
    isbn VARCHAR(20) UNIQUE NOT NULL,
    published_year INT CHECK (published_year > 0 AND published_year <= EXTRACT(YEAR FROM CURRENT_DATE)),
    author_id INT NOT NULL,
    available_copies INT NOT NULL DEFAULT 1 CHECK (available_copies >= 0),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_author FOREIGN KEY (author_id) REFERENCES authors(author_id) ON DELETE RESTRICT
);

-- Tabla 3: members (Miembros / Lectores de la biblioteca)
CREATE TABLE members (
    member_id SERIAL PRIMARY KEY,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    phone VARCHAR(20),
    join_date DATE DEFAULT CURRENT_DATE,
    is_active BOOLEAN DEFAULT TRUE
);

-- Tabla 4: loans (Préstamos - Tabla transaccional)
CREATE TABLE loans (
    loan_id SERIAL PRIMARY KEY,
    book_id INT NOT NULL,
    member_id INT NOT NULL,
    loan_date DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date DATE NOT NULL,
    return_date DATE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_book FOREIGN KEY (book_id) REFERENCES books(book_id) ON DELETE RESTRICT,
    CONSTRAINT fk_member FOREIGN KEY (member_id) REFERENCES members(member_id) ON DELETE CASCADE,
    CONSTRAINT chk_dates CHECK (due_date >= loan_date)
);

-- ==============================================================================
-- 3. ASIGNACIÓN DE PERMISOS
-- ==============================================================================

-- Permisos del bibliotecario (CRUD completo)
GRANT USAGE ON SCHEMA public TO librarian_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO librarian_role;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO librarian_role;

-- Permisos del miembro (Solo lectura en catálogos)
GRANT USAGE ON SCHEMA public TO member_role;
GRANT SELECT ON authors, books TO member_role;

-- ==============================================================================
-- 4. INSERCIÓN DE DATOS SEMILLA (Seed Data)
-- ==============================================================================

-- Insertar Autores
INSERT INTO authors (first_name, last_name, birth_date) VALUES
('Gabriel', 'García Márquez', '1927-03-06'),
('J.K.', 'Rowling', '1965-07-31'),
('George', 'Orwell', '1903-06-25'),
('Isabel', 'Allende', '1942-08-02');

-- Insertar Libros
INSERT INTO books (title, isbn, published_year, author_id, available_copies) VALUES
('Cien años de soledad', '978-0307474728', 1967, 1, 5),
('Harry Potter y la piedra filosofal', '978-8498384376', 1997, 2, 3),
('1984', '978-0451524935', 1949, 3, 4),
('Rebelión en la granja', '978-0451526342', 1945, 3, 2),
('La casa de los espíritus', '978-0553383805', 1982, 4, 3);

-- Insertar Miembros
INSERT INTO members (first_name, last_name, email, phone) VALUES
('Juan', 'Pérez', 'juan.perez@email.com', '+34600111222'),
('María', 'Gómez', 'maria.gomez@email.com', '+34600333444'),
('Carlos', 'López', 'carlos.lopez@email.com', '+34600555666');

-- Insertar Préstamos
INSERT INTO loans (book_id, member_id, loan_date, due_date, return_date) VALUES
(1, 1, CURRENT_DATE - INTERVAL '20 days', CURRENT_DATE - INTERVAL '5 days', CURRENT_DATE - INTERVAL '10 days'), -- Devuelto a tiempo
(3, 2, CURRENT_DATE - INTERVAL '5 days', CURRENT_DATE + INTERVAL '10 days', NULL),                                -- En préstamo (Activo)
(2, 3, CURRENT_DATE - INTERVAL '15 days', CURRENT_DATE - INTERVAL '5 days', NULL);                                -- En préstamo (Vencido)

-- ==============================================================================
-- 5. CONSULTAS DE EJEMPLO (DML) - Ejecutar individualmente en psql o pgAdmin
-- ==============================================================================


-- A. Consultar el catálogo completo de libros con sus respectivos autores:
SELECT 
    b.title AS titulo_libro, 
    b.isbn, 
    a.first_name || ' ' || a.last_name AS autor, 
    b.available_copies AS copias_disponibles
FROM books b
JOIN authors a ON b.author_id = a.author_id
ORDER BY b.title;

-- B. Ver préstamos activos y calcular los días restantes o vencidos:
SELECT 
    m.first_name || ' ' || m.last_name AS lector, 
    b.title AS libro, 
    l.loan_date AS fecha_prestamo, 
    l.due_date AS fecha_limite,
    CURRENT_DATE - l.due_date AS dias_vencidos -- Si es positivo, está vencido
FROM loans l
JOIN members m ON l.member_id = m.member_id
JOIN books b ON l.book_id = b.book_id
WHERE l.return_date IS NULL;

-- C. Historial de un usuario específico (Ej. María Gómez):
SELECT 
    b.title AS libro_prestado, 
    l.loan_date, 
    l.return_date,
    CASE 
        WHEN l.return_date IS NULL THEN 'Pendiente'
        ELSE 'Devuelto'
    END AS estado
FROM loans l
JOIN books b ON l.book_id = b.book_id
JOIN members m ON l.member_id = m.member_id
WHERE m.email = 'maria.gomez@email.com';

-- D. Reporte de cantidad de libros por autor:
SELECT 
    a.first_name || ' ' || a.last_name AS autor, 
    COUNT(b.book_id) AS total_libros_diferentes,
    SUM(b.available_copies) AS total_ejemplares
FROM authors a
LEFT JOIN books b ON a.author_id = b.author_id
GROUP BY a.author_id, a.first_name, a.last_name
ORDER BY total_libros_diferentes DESC;
