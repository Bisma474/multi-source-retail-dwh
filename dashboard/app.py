import os
import pandas as pd
import plotly.express as px
import pymssql
import streamlit as st

st.set_page_config(
    page_title="Northwind Data Warehouse Analytics",
    page_icon="📊",
    layout="wide",
)


def get_connection():
    return pymssql.connect(
        server=os.getenv("DB_HOST", "localhost"),
        port=int(os.getenv("DB_PORT", "1433")),
        user=os.getenv("DB_USER", "sa"),
        password=os.getenv("DB_PASSWORD", "Northwind!DWH2025"),
        database=os.getenv("DB_NAME", "DW_Northwind"),
    )


@st.cache_data(ttl=300)
def run_query(query: str) -> pd.DataFrame:
    with get_connection() as conn:
        return pd.read_sql(query, conn)


st.title("Northwind Global Distributors — Data Warehouse Analytics")
st.caption("Powered by `DW_Northwind` Star/Snowflake Schema (SQL Server + SSIS ETL)")

try:
    kpi_df = run_query("""
        SELECT
            CAST(SUM(SalesAmount) AS FLOAT) AS TotalRevenue,
            SUM(Quantity) AS TotalUnits,
            COUNT(*) AS OrderLines,
            COUNT(DISTINCT CustomerKey) AS ActiveCustomers
        FROM dbo.Sales
    """)
except Exception as exc:
    st.error(f"Could not connect to DW_Northwind: {exc}")
    st.stop()

kpi = kpi_df.iloc[0]
c1, c2, c3, c4 = st.columns(4)
c1.metric("Total Revenue", f"${kpi['TotalRevenue']:,.2f}")
c2.metric("Total Units Sold", f"{int(kpi['TotalUnits']):,}")
c3.metric("Order Line Items", f"{int(kpi['OrderLines']):,}")
c4.metric("Active Customers", f"{int(kpi['ActiveCustomers']):,}")

st.divider()

col_left, col_right = st.columns(2)

with col_left:
    st.subheader("Revenue by Category")
    cat_df = run_query("""
        SELECT c.CategoryName, CAST(SUM(s.SalesAmount) AS FLOAT) AS Revenue
        FROM dbo.Sales s
        JOIN dbo.Product p ON s.ProductKey = p.ProductKey
        JOIN dbo.Category c ON p.CategoryKey = c.CategoryKey
        GROUP BY c.CategoryName
        ORDER BY Revenue DESC
    """)
    fig_cat = px.bar(cat_df, x="CategoryName", y="Revenue", text_auto=".2s", color="CategoryName")
    fig_cat.update_layout(showlegend=False, xaxis_title="", yaxis_title="Revenue ($)")
    st.plotly_chart(fig_cat, use_container_width=True)

with col_right:
    st.subheader("Revenue by Standardized Customer Gender")
    gender_df = run_query("""
        SELECT ccc.Gender, CAST(SUM(s.SalesAmount) AS FLOAT) AS Revenue
        FROM dbo.Sales s
        JOIN dbo.Customer c ON s.CustomerKey = c.CustomerKey
        JOIN dbo.CustomerContactCategory ccc ON c.CustomerCategKey = ccc.CustomerCategKey
        GROUP BY ccc.Gender
    """)
    fig_gender = px.pie(gender_df, names="Gender", values="Revenue", hole=0.45)
    st.plotly_chart(fig_gender, use_container_width=True)

col_a, col_b = st.columns(2)

with col_a:
    st.subheader("Monthly Sales Trend")
    trend_df = run_query("""
        SELECT t.[Year], t.MonthName, MONTH(t.[Date]) AS MonthNum,
               CAST(SUM(s.SalesAmount) AS FLOAT) AS Revenue
        FROM dbo.Sales s
        JOIN dbo.Time t ON s.OrderDateKey = t.TimeKey
        GROUP BY t.[Year], t.MonthName, MONTH(t.[Date])
        ORDER BY t.[Year], MonthNum
    """)
    trend_df["Period"] = trend_df["Year"].astype(str) + "-" + trend_df["MonthNum"].astype(str).str.zfill(2)
    fig_trend = px.line(trend_df, x="Period", y="Revenue", markers=True)
    fig_trend.update_layout(xaxis_title="Year-Month", yaxis_title="Revenue ($)")
    st.plotly_chart(fig_trend, use_container_width=True)

with col_b:
    st.subheader("Employee Sales by Country")
    emp_df = run_query("""
        SELECT ec.Country,
               e.FirstName + ' ' + e.LastName AS Employee,
               CAST(SUM(s.SalesAmount) AS FLOAT) AS Revenue
        FROM dbo.Sales s
        JOIN dbo.Employee e ON s.EmployeeKey = e.EmployeeKey
        JOIN dbo.EmployeeCity ec ON e.EmpCityKey = ec.EmpCityKey
        GROUP BY ec.Country, e.FirstName, e.LastName
        ORDER BY Revenue DESC
    """)
    fig_emp = px.bar(emp_df, x="Employee", y="Revenue", color="Country", text_auto=".2s")
    fig_emp.update_layout(xaxis_title="", yaxis_title="Revenue ($)")
    st.plotly_chart(fig_emp, use_container_width=True)

st.subheader("Top 10 Products & Top 10 Customers")
t1, t2 = st.columns(2)

with t1:
    top_prod = run_query("""
        SELECT TOP 10 p.ProductName, c.CategoryName,
               SUM(s.Quantity) AS UnitsSold,
               CAST(SUM(s.SalesAmount) AS FLOAT) AS Revenue
        FROM dbo.Sales s
        JOIN dbo.Product p ON s.ProductKey = p.ProductKey
        JOIN dbo.Category c ON p.CategoryKey = c.CategoryKey
        GROUP BY p.ProductName, c.CategoryName
        ORDER BY Revenue DESC
    """)
    st.dataframe(top_prod, use_container_width=True, hide_index=True)

with t2:
    top_cust = run_query("""
        SELECT TOP 10 c.CustomerID, c.CompanyName, ccc.Gender,
               CAST(SUM(s.SalesAmount) AS FLOAT) AS Revenue
        FROM dbo.Sales s
        JOIN dbo.Customer c ON s.CustomerKey = c.CustomerKey
        JOIN dbo.CustomerContactCategory ccc ON c.CustomerCategKey = ccc.CustomerCategKey
        GROUP BY c.CustomerID, c.CompanyName, ccc.Gender
        ORDER BY Revenue DESC
    """)
    st.dataframe(top_cust, use_container_width=True, hide_index=True)
