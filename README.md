# 📘 README.md — E-Commerce Order Management System (MySQL)

---

## 📌 Overview

The **E-Commerce Order Management System** is a database project built using **MySQL**.  
It demonstrates real-world concepts of **database design, constraints, triggers, stored procedures, transactions, indexing, and reporting queries**.

The system simulates how an e-commerce platform manages products, customers, orders, payments, and shipments — all while ensuring **data integrity and business logic enforcement inside the database**.

---

## 🎯 Features

- **Database schema** with proper normalization (Products, Customers, Orders, Order Items, Payments, Shipments, Categories)  
- **Constraints & relationships**: Primary keys, foreign keys, unique constraints, and checks  
- **Trigger**: Automatically calculates order totals, validates stock, decrements inventory, and prevents overselling  
- **Stored Procedure**: Handles atomic payments (`sp_pay_order`) with transactions and validations  
- **Transactions**: Ensures consistency for critical operations (e.g., payment processing)  
- **Indexes**: For fast lookups on frequently queried columns  
- **Sample Data**: Customers, categories, products, orders, and order items  
- **Reporting Queries**: Business insights such as top products, revenue by month, low stock alerts, and repeat customers  

---

## 🏗️ Database Schema (ER Model)

**Main entities:**
- `customers` – Registered buyers  
- `categories` – Product categories (Mobiles, Laptops, Accessories)  
- `products` – Items available for purchase (with stock & price)  
- `orders` – Orders placed by customers  
- `order_items` – Products inside each order  
- `payments` – Transactions linked to orders  
- `shipments` – Delivery status of orders  

---

## ⚙️ Setup Instructions

1. Install **MySQL 8+** and open MySQL Workbench (or CLI)  
2. Create a new database:
   ```sql
   CREATE DATABASE ecommerce_demo;
   USE ecommerce_demo;
