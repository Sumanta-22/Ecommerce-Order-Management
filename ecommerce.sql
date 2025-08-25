-- ==========================================================
-- E-COMMERCE ORDER MANAGEMENT (MySQL 8+) — ecommerce_demo.sql
-- ==========================================================

-- Safety: start fresh (optional)
SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0;
SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0;

DROP DATABASE IF EXISTS ecommerce_demo;
CREATE DATABASE ecommerce_demo;
USE ecommerce_demo;

-- =================
-- 1) CORE TABLES
-- =================

-- Customers
CREATE TABLE customers (
  customer_id     BIGINT PRIMARY KEY AUTO_INCREMENT,
  full_name       VARCHAR(120) NOT NULL,
  email           VARCHAR(180) NOT NULL UNIQUE,
  phone           VARCHAR(20),
  address_line1   VARCHAR(200),
  city            VARCHAR(80),
  state           VARCHAR(80),
  country         VARCHAR(80) DEFAULT 'India',
  created_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Categories
CREATE TABLE categories (
  category_id   BIGINT PRIMARY KEY AUTO_INCREMENT,
  category_name VARCHAR(100) NOT NULL UNIQUE
);

-- Products
CREATE TABLE products (
  product_id   BIGINT PRIMARY KEY AUTO_INCREMENT,
  product_name VARCHAR(150) NOT NULL,
  category_id  BIGINT NOT NULL,
  sku          VARCHAR(50)  NOT NULL UNIQUE,
  price        DECIMAL(10,2) NOT NULL CHECK (price >= 0),
  stock        INT NOT NULL CHECK (stock >= 0),
  is_active    TINYINT(1) NOT NULL DEFAULT 1,
  created_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_products_category
    FOREIGN KEY (category_id) REFERENCES categories(category_id)
      ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE INDEX idx_products_category ON products(category_id);
CREATE INDEX idx_products_active   ON products(is_active);

-- Orders
CREATE TABLE orders (
  order_id       BIGINT PRIMARY KEY AUTO_INCREMENT,
  customer_id    BIGINT NOT NULL,
  order_date     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  status         ENUM('PLACED','PAID','SHIPPED','CANCELLED','REFUNDED') NOT NULL DEFAULT 'PLACED',
  payment_status ENUM('PENDING','PAID','FAILED') NOT NULL DEFAULT 'PENDING',
  total_amount   DECIMAL(12,2) NOT NULL DEFAULT 0.00,
  CONSTRAINT fk_orders_customer
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
      ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE INDEX idx_orders_customer_date ON orders(customer_id, order_date);

-- Order Items
CREATE TABLE order_items (
  order_item_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  order_id      BIGINT NOT NULL,
  product_id    BIGINT NOT NULL,
  quantity      INT NOT NULL CHECK (quantity > 0),
  unit_price    DECIMAL(10,2) NOT NULL,
  line_total    DECIMAL(12,2) NOT NULL,
  CONSTRAINT fk_items_order
    FOREIGN KEY (order_id) REFERENCES orders(order_id)
      ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_items_product
    FOREIGN KEY (product_id) REFERENCES products(product_id)
      ON UPDATE CASCADE ON DELETE RESTRICT,
  UNIQUE KEY uq_order_product (order_id, product_id)  -- one product per order line
);

CREATE INDEX idx_items_order   ON order_items(order_id);
CREATE INDEX idx_items_product ON order_items(product_id);

-- Payments
CREATE TABLE payments (
  payment_id  BIGINT PRIMARY KEY AUTO_INCREMENT,
  order_id    BIGINT NOT NULL,
  paid_at     DATETIME,
  method      ENUM('CARD','UPI','COD','NETBANKING') NOT NULL,
  amount      DECIMAL(12,2) NOT NULL CHECK (amount >= 0),
  status      ENUM('PENDING','SUCCESS','FAILED') NOT NULL DEFAULT 'PENDING',
  reference   VARCHAR(120),
  CONSTRAINT fk_payments_order
    FOREIGN KEY (order_id) REFERENCES orders(order_id)
      ON UPDATE CASCADE ON DELETE CASCADE
);

CREATE INDEX idx_payments_order ON payments(order_id);

-- Shipments
CREATE TABLE shipments (
  shipment_id BIGINT PRIMARY KEY AUTO_INCREMENT,
  order_id    BIGINT NOT NULL,
  shipped_at  DATETIME,
  carrier     VARCHAR(50),
  tracking_no VARCHAR(80),
  status      ENUM('PENDING','IN_TRANSIT','DELIVERED','RETURNED') NOT NULL DEFAULT 'PENDING',
  CONSTRAINT fk_shipments_order
    FOREIGN KEY (order_id) REFERENCES orders(order_id)
      ON UPDATE CASCADE ON DELETE CASCADE
);

-- ===========================
-- 2) TRIGGER (business rules)
-- ===========================
DELIMITER $$

DROP TRIGGER IF EXISTS trg_order_items_before_insert $$
CREATE TRIGGER trg_order_items_before_insert
BEFORE INSERT ON order_items
FOR EACH ROW
BEGIN
  DECLARE v_price DECIMAL(10,2);
  DECLARE v_stock INT;

  -- Lock product row to avoid race conditions
  SELECT price, stock INTO v_price, v_stock
  FROM products
  WHERE product_id = NEW.product_id
  FOR UPDATE;

  IF v_stock IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Product not found';
  END IF;

  -- Validate stock
  IF v_stock < NEW.quantity THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Insufficient stock for this product';
  END IF;

  -- Stamp unit price and compute line total
  SET NEW.unit_price = v_price;
  SET NEW.line_total = ROUND(NEW.unit_price * NEW.quantity, 2);

  -- Decrement stock
  UPDATE products
    SET stock = stock - NEW.quantity
  WHERE product_id = NEW.product_id;

  -- Recompute order total including this new row
  UPDATE orders o
     SET o.total_amount = (
       SELECT IFNULL(SUM(line_total),0)
       FROM order_items
       WHERE order_id = NEW.order_id
     ) + NEW.line_total
   WHERE o.order_id = NEW.order_id;
END $$
DELIMITER ;

-- ==================================
-- 3) STORED PROCEDURE (take payment)
-- ==================================
DELIMITER $$

DROP PROCEDURE IF EXISTS sp_pay_order $$
CREATE PROCEDURE sp_pay_order(
  IN p_order_id BIGINT,
  IN p_amount   DECIMAL(12,2),
  IN p_method   ENUM('CARD','UPI','COD','NETBANKING'),
  IN p_reference VARCHAR(120)
)
BEGIN
  DECLARE v_total DECIMAL(12,2);

  DECLARE exit handler FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;

  -- Lock the order row while validating and updating
  SELECT total_amount INTO v_total
  FROM orders
  WHERE order_id = p_order_id
  FOR UPDATE;

  IF v_total IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Order not found';
  END IF;

  -- Require exact payment (simple demo rule)
  IF p_amount <> v_total THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Payment amount mismatch';
  END IF;

  INSERT INTO payments(order_id, paid_at, method, amount, status, reference)
  VALUES (p_order_id, NOW(), p_method, p_amount, 'SUCCESS', p_reference);

  UPDATE orders
     SET payment_status = 'PAID',
         status = 'PAID'
   WHERE order_id = p_order_id;

  COMMIT;
END $$
DELIMITER ;

-- =================
-- 4) SAMPLE DATA
-- =================
INSERT INTO categories (category_name) VALUES
('Mobiles'), ('Laptops'), ('Accessories');

INSERT INTO products (product_name, category_id, sku, price, stock) VALUES
('Pixel 8a',        1, 'MOB-PIX8A', 39999.00, 25),
('iPhone 14',       1, 'MOB-IP14',  58999.00, 15),
('ThinkPad E14',    2, 'LAP-E14',   70999.00, 10),
('MacBook Air M2',  2, 'LAP-MBA2',  99999.00,  8),
('USB-C Cable 1m',  3, 'ACC-USBC',     499.00, 200);

INSERT INTO customers (full_name, email, phone, city, state)
VALUES
('Aarav Mehta', 'aarav@example.com', '9876543210', 'Mumbai', 'MH'),
('Neha Sharma', 'neha@example.com',  '9876501234', 'Bengaluru', 'KA'),
('Rahul Sen',   'rahul@example.com', '9000000001', 'Kolkata', 'WB');

-- Create a few orders (order totals will start at 0; trigger will handle totals on item insert)
INSERT INTO orders (customer_id, order_date) VALUES
(1, NOW()), (2, NOW()), (1, NOW());

-- Add items (put 0 for prices — trigger stamps price/line_total, updates stock and order total)
INSERT INTO order_items (order_id, product_id, quantity, unit_price, line_total) VALUES
(1, 1, 1, 0, 0),     -- Pixel 8a x1
(1, 5, 2, 0, 0),     -- USB-C Cable x2
(2, 3, 1, 0, 0),     -- ThinkPad E14 x1
(3, 2, 1, 0, 0),     -- iPhone 14 x1
(3, 5, 3, 0, 0);     -- USB-C Cable x3

-- Optional: mark one order as paid using the procedure
SET @amt := (SELECT total_amount FROM orders WHERE order_id = 1);
CALL sp_pay_order(1, @amt, 'UPI', 'TXN-UPI-001');

-- ===========================
-- 5) HANDY REPORTING VIEWS (optional)
-- ===========================
-- Revenue by product category (paid & pending)
CREATE OR REPLACE VIEW v_revenue_by_category AS
SELECT cat.category_name,
       ROUND(SUM(oi.line_total),2) AS revenue
FROM order_items oi
JOIN products p  ON p.product_id = oi.product_id
JOIN categories cat ON cat.category_id = p.category_id
JOIN orders o ON o.order_id = oi.order_id
WHERE o.payment_status IN ('PAID','PENDING')
GROUP BY cat.category_name;

-- Basic order summary view
CREATE OR REPLACE VIEW v_order_summary AS
SELECT o.order_id,
       o.order_date,
       c.full_name AS customer,
       o.status,
       o.payment_status,
       o.total_amount
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id;

-- Restore FK/unique checks
SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS;
SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS;

-- ==============
-- DONE ✅
-- ==============
