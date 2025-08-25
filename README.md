# 🛒 E-Commerce Order Management System (MySQL)

This project demonstrates a **real-world database solution** for managing customers, products, orders, payments, and shipments in an e-commerce environment.  
It highlights the use of **SQL triggers, stored procedures, transactions, and analytical queries** to enforce business rules, ensure data integrity, and generate valuable business insights.

---

## ✨ Features
- 📦 **Normalized schema** covering customers, products, orders, payments, and shipments  
- ⚡ **Trigger** for real-time stock validation & automatic order total calculation  
- 🔒 **Stored procedure with transactions** for secure, atomic payment processing  
- 📊 **Analytical queries** for revenue tracking, best-selling products, and low-stock alerts  
- 🚀 **Indexes** on key columns for optimized query performance  

---

## ⚙️ Tech Stack
- **Database:** MySQL 8+  
- **Concepts Used:** Triggers, Stored Procedures, Transactions, Indexing, Reporting Queries  

---

## 🚀 Usage Example

```sql
-- 1. Create an order
INSERT INTO orders (customer_id, order_date) VALUES (1, NOW());

-- 2. Add items (trigger validates stock & updates totals)
INSERT INTO order_items (order_id, product_id, quantity, unit_price, line_total)
VALUES (1, 2, 1, 0, 0);

-- 3. Process payment with stored procedure
SET @amt = (SELECT total_amount FROM orders WHERE order_id = 1);
CALL sp_pay_order(1, @amt, 'UPI', 'TXN12345');
