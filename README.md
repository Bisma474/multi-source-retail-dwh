# Northwind Multi-Source Data Warehouse & ETL Pipeline

An end-to-end **Data Engineering** project that integrates two independent OLTP transactional databases (`Northwind_Source1` and `Northwind_Source2`) and heterogeneous external marketing files into a unified **SQL Server Dimensional Data Warehouse (`DW_Northwind`)**, complete with **SSIS ETL packages**, **Docker Compose** reproducibility, **T-SQL data quality checks**, and a **Streamlit analytics dashboard**.

---

## Architecture Overview

```mermaid
flowchart LR
    subgraph Sources ["Heterogeneous Sources"]
        S1["Northwind_Source1\n(SQL Server OLTP)"]
        S2["Northwind_Source2\n(SQL Server OLTP)"]
        F1["External File 1\n(CSV: M / F)"]
        F2["External File 2\n(DOCX: 1 / 0)"]
    end

    subgraph ETL ["ETL Layer (SSIS / Docker T-SQL)"]
        STG["Staging Load\n(ssis/01_staging)"]
        TRF["Transform & Harmonize\n- Deduplicate overlapping records\n- Standardize Gender (Male/Female)\n- Generate continuous TimeKey\n- Resolve Surrogate & Business Keys"]
    end

    subgraph DW ["Data Warehouse (DW_Northwind)"]
        DIM["9 Dimension Tables\n(Customer, Product, Category,\nEmployee, EmployeeCity, Time,\nSupplier, Shipper, ContactCategory)"]
        FACT["Fact Table: dbo.Sales\n(Grain: Order Line Item)"]
    end

    subgraph Serving ["Validation & Analytics"]
        QA["T-SQL Data Quality\n& Reconciliation"]
        UI["Streamlit Analytics\nDashboard (:8501)"]
    end

    S1 & S2 & F1 & F2 --> STG --> TRF --> DIM --> FACT --> QA & UI
```

---

## Key Data Engineering Challenges Solved

1. **Cross-Source Deduplication & Overlap Resolution**: Customers (e.g., `C0003 - Gamma Foods`), products, categories, and employees overlap across `Northwind_Source1` and `Northwind_Source2`. Records are harmonized before loading into dimensions.
2. **Heterogeneous Schema & Encoding Standardization**: External marketing datasets encode customer gender differently (`"M"/"F"` in CSV vs. `"1"/"0"` in DOCX). Values are standardized into `dbo.CustomerContactCategory` (`Male` / `Female` / `Unknown`).
3. **Hybrid Key Strategy**:
   - **Business Keys** preserved for `Category`, `Product`, `Supplier`, `Shipper`, `Employee`, and `Time` (`YYYYMMDD` integer).
   - **Surrogate Keys (`IDENTITY`)** generated for `Customer`, `CustomerContactCategory`, `EmployeeCity`, and `Sales`.
4. **Continuous Time Dimension**: Generates a gap-free calendar table (`TimeKey = YEAR*10000 + MONTH*100 + DAY`) spanning the full order date range.
5. **Dependency-Ordered Control Flow**: Loads parent dimensions (`CustomerContactCategory`, `EmployeeCity`, `Category`) before child dimensions (`Customer`, `Employee`, `Product`), and all dimensions before `dbo.Sales`.

---

## Repository Structure

```text
├── dashboard/                  # Python + Streamlit analytics dashboard
│   ├── app.py
│   ├── Dockerfile
│   └── requirements.txt
├── data/external/              # External marketing gender files
├── docker/
│   └── init-db.sh              # Automated SQL Server schema + ETL init
├── docs/diagrams/              # BPMN control flow, schemas & SSIS data flows
├── sql/
│   ├── 01_sources/             # OLTP Source 1 & Source 2 DDL + seed scripts
│   ├── 02_warehouse/           # DW_Northwind DDL + Docker T-SQL ETL script
│   └── 03_validation/          # Row-count, orphan-key & BI validation queries
├── ssis/
│   ├── 01_staging/             # SSIS staging extraction solution (DW_PROJECT)
│   └── 02_warehouse_load/      # SSIS dimension & fact load solution (final)
├── docker-compose.yml
└── .env.example
```

---

## Quickstart (Docker Compose — Recommended)

Spin up **SQL Server 2022**, initialize all three databases (`Northwind_Source1`, `Northwind_Source2`, `DW_Northwind`), run the ETL load, and launch the **Streamlit Analytics Dashboard**:

```bash
# 1. (Optional) Customize credentials
cp .env.example .env

# 2. Start SQL Server, initialize databases, and launch the dashboard
docker compose up -d --build
```

Once running:
- **Analytics Dashboard**: Open `http://localhost:8501`
- **SQL Server**: Connect on `localhost:1433` (user: `sa`, password from `.env` or `Northwind!DWH2025`)

---

## Running SSIS Packages (Windows / Visual Studio SSDT)

1. Ensure SQL Server (`localhost\SQLEXPRESS` or Docker `localhost,1433`) has `Northwind_Source1`, `Northwind_Source2`, and `DW_Northwind` created from `sql/01_sources/` and `sql/02_warehouse/01_dw_northwind_schema.sql`.
2. Open `ssis/01_staging/DW_PROJECT.sln` in Visual Studio (SSDT) and execute `Package.dtsx` to stage raw sources.
3. Open `ssis/02_warehouse_load/final.sln` and execute `Package.dtsx` to load dimensions and `dbo.Sales`.

---

## Data Quality & Validation

Run [sql/03_validation/data_quality_checks.sql](sql/03_validation/data_quality_checks.sql) against `DW_Northwind` to verify:
- Source-to-warehouse line-item row count reconciliation
- Zero orphan foreign keys across `Sales` and all 9 dimensions
- Unique business keys on `dbo.Customer(CustomerID)`
- Category and standardized-gender revenue aggregations

---

## Analytics Dashboard Preview

![KPI Summary](docs/diagrams/dashboard_kpis.png)
![Revenue by Category & Standardized Gender](docs/diagrams/dashboard_category_gender.png)
![Monthly Sales Trend & Employee Sales by Country](docs/diagrams/dashboard_trends_employees.png)
![Top 10 Products & Top 10 Customers](docs/diagrams/dashboard_top_tables.png)

---

## Visual Documentation

| Diagram | Preview |
| :--- | :--- |
| **DW Star/Snowflake Schema** | [dw_northwind_schema.png](docs/diagrams/dw_northwind_schema.png) |
| **OLTP Source Schema** | [oltp_source_schema.png](docs/diagrams/oltp_source_schema.png) |
| **ETL Control Flow (BPMN)** | [etl_control_flow_bpmn.png](docs/diagrams/etl_control_flow_bpmn.png) |
| **SSIS Data Flow — Sales** | [ssis_data_flow_sales.png](docs/diagrams/ssis_data_flow_sales.png) |
