-- Databricks notebook source
-- MAGIC %md # ABAC HR demo: one query, four personas
-- MAGIC Synthetic HR data. Every column carries one governed tag, `hr_pii_demo_tag`, with four sensitivity tiers. Employee ID columns also carry a reporting-line scope tag. **Four policies set once on the catalog** (three column masks and one row filter) protect every table, view and metric view below.
-- MAGIC
-- MAGIC | Tier | Examples |
-- MAGIC |---|---|
-- MAGIC | 1 Internal | name, title, department |
-- MAGIC | 2 Confidential | home address, date of birth, personal phone |
-- MAGIC | 3 Restricted | performance rating, review text, salary |
-- MAGIC | 4 Highly restricted | SSN, medical leave reason |
-- MAGIC
-- MAGIC Each persona cell switches persona, then runs **the same query on the whole employees table, with no WHERE clause**. Watch the row count and the masked columns change. Our people manager is **Anya Nguyen (W00030)**, Senior Manager in Finance: her reporting line is 46 people, and her own manager is Priya Nguyen, Head of Finance.
-- MAGIC
-- MAGIC _Personas switch through a demo-only override table (`glb_governance.persona_override`). In production, group membership and the HR hierarchy decide the persona, and the override table doesn't exist._

-- COMMAND ----------

USE CATALOG mbarrett_hr_demo_aws_sandbox_catalog;

-- COMMAND ----------

-- MAGIC %md ## 1. HR analyst
-- MAGIC The default persona for anyone in HR without extra entitlements. Sees **everyone**, with **Tiers 1-2** in clear (org data and personal details like home address). Performance, comp and Tier 4 stay masked.
-- MAGIC
-- MAGIC | Data | Tier | Sees it? |
-- MAGIC |---|---|---|
-- MAGIC | Name, title, department | 1 | Visible |
-- MAGIC | Home address | 2 | Visible |
-- MAGIC | Performance rating | 3 | Masked (`****`) |
-- MAGIC | Base salary | 3 | Masked (NULL) |
-- MAGIC | SSN | 4 | Masked (`****`) |
-- MAGIC | Rows | | All 2,000 employees, starting with the CEO |

-- COMMAND ----------

DELETE FROM glb_governance.persona_override WHERE user_name = current_user();
INSERT INTO glb_governance.persona_override VALUES (current_user(), 'hr_analyst', NULL);

-- No WHERE clause: the row filter policy alone decides which rows come back
SELECT glb_governance.current_persona() AS viewing_as,
       e.employee_id, e.full_name, e.job_title, d.dept_name,
       m.full_name AS reports_to,
       p.rating, c.base_salary, e.home_address, e.ssn
FROM glb_silver.employees e
JOIN glb_silver.departments d ON d.dept_id = e.dept_id
LEFT JOIN glb_silver.employees m ON m.employee_id = e.manager_id
LEFT JOIN glb_silver.performance p ON p.employee_id = e.employee_id AND p.review_year = 2026
LEFT JOIN tr_silver.compensation c ON c.employee_id = e.employee_id
ORDER BY int(substr(e.job_level, 2)) DESC, e.full_name;

-- COMMAND ----------

-- MAGIC %md ## 2. People manager: Anya Nguyen (W00030)
-- MAGIC Anyone with at least one report. Sees **Tiers 1-3**, but **only for people in her reporting line**: everyone below her at any depth, plus herself (46 people). Her own manager, the CEO and other departments drop out, so her own `reports_to` comes back empty.
-- MAGIC
-- MAGIC | Data | Tier | Sees it? |
-- MAGIC |---|---|---|
-- MAGIC | Name, title, department | 1 | Visible |
-- MAGIC | Home address | 2 | Visible |
-- MAGIC | Performance rating | 3 | Visible |
-- MAGIC | Base salary | 3 | Visible |

-- MAGIC | SSN | 4 | Masked (`****`) |
-- MAGIC | Rows | | 46: Anya, her 3 managers and their 42 analysts. Nobody else in the company, including the CEO and her own manager |

-- COMMAND ----------

DELETE FROM glb_governance.persona_override WHERE user_name = current_user();
INSERT INTO glb_governance.persona_override VALUES (current_user(), 'people_manager', 'W00030');

-- No WHERE clause: the row filter policy alone decides which rows come back
SELECT glb_governance.current_persona() AS viewing_as,
       e.employee_id, e.full_name, e.job_title, d.dept_name,
       m.full_name AS reports_to,
       p.rating, c.base_salary, e.home_address, e.ssn
FROM glb_silver.employees e
JOIN glb_silver.departments d ON d.dept_id = e.dept_id
LEFT JOIN glb_silver.employees m ON m.employee_id = e.manager_id
LEFT JOIN glb_silver.performance p ON p.employee_id = e.employee_id AND p.review_year = 2026
LEFT JOIN tr_silver.compensation c ON c.employee_id = e.employee_id
ORDER BY int(substr(e.job_level, 2)) DESC, e.full_name;

-- COMMAND ----------

-- MAGIC %md ## 3. HR trusted (HRBP)
-- MAGIC HR business partners in the trusted group. Sees **everyone** with **Tiers 1-3** in clear. Tier 4 stays masked.
-- MAGIC
-- MAGIC | Data | Tier | Sees it? |
-- MAGIC |---|---|---|
-- MAGIC | Name, title, department | 1 | Visible |
-- MAGIC | Home address | 2 | Visible |
-- MAGIC | Performance rating | 3 | Visible |
-- MAGIC | Base salary | 3 | Visible (including the CEO's 2,500,000) |

-- MAGIC | SSN | 4 | Masked (`****`) |
-- MAGIC | Rows | | All 2,000 employees, starting with the CEO |

-- COMMAND ----------

DELETE FROM glb_governance.persona_override WHERE user_name = current_user();
INSERT INTO glb_governance.persona_override VALUES (current_user(), 'hr_trusted', NULL);

-- No WHERE clause: the row filter policy alone decides which rows come back
SELECT glb_governance.current_persona() AS viewing_as,
       e.employee_id, e.full_name, e.job_title, d.dept_name,
       m.full_name AS reports_to,
       p.rating, c.base_salary, e.home_address, e.ssn
FROM glb_silver.employees e
JOIN glb_silver.departments d ON d.dept_id = e.dept_id
LEFT JOIN glb_silver.employees m ON m.employee_id = e.manager_id
LEFT JOIN glb_silver.performance p ON p.employee_id = e.employee_id AND p.review_year = 2026
LEFT JOIN tr_silver.compensation c ON c.employee_id = e.employee_id
ORDER BY int(substr(e.job_level, 2)) DESC, e.full_name;

-- COMMAND ----------

-- MAGIC %md ## 4. ER / Legal / Benefits
-- MAGIC Employee relations, legal and benefits administration. The only persona that sees **all four tiers**.
-- MAGIC
-- MAGIC | Data | Tier | Sees it? |
-- MAGIC |---|---|---|
-- MAGIC | Name, title, department | 1 | Visible |
-- MAGIC | Home address | 2 | Visible |
-- MAGIC | Performance rating | 3 | Visible |
-- MAGIC | Base salary | 3 | Visible |

-- MAGIC | SSN | 4 | Visible |
-- MAGIC | Rows | | All 2,000 employees, starting with the CEO |

-- COMMAND ----------

DELETE FROM glb_governance.persona_override WHERE user_name = current_user();
INSERT INTO glb_governance.persona_override VALUES (current_user(), 'er_legal', NULL);

-- No WHERE clause: the row filter policy alone decides which rows come back
SELECT glb_governance.current_persona() AS viewing_as,
       e.employee_id, e.full_name, e.job_title, d.dept_name,
       m.full_name AS reports_to,
       p.rating, c.base_salary, e.home_address, e.ssn
FROM glb_silver.employees e
JOIN glb_silver.departments d ON d.dept_id = e.dept_id
LEFT JOIN glb_silver.employees m ON m.employee_id = e.manager_id
LEFT JOIN glb_silver.performance p ON p.employee_id = e.employee_id AND p.review_year = 2026
LEFT JOIN tr_silver.compensation c ON c.employee_id = e.employee_id
ORDER BY int(substr(e.job_level, 2)) DESC, e.full_name;

-- COMMAND ----------

-- MAGIC %md ## 5. The same rules flow into the metric view and the gold views
-- MAGIC Switch back to **Anya**. The comp metric view (`tr_gold.mv_total_comp`) and the gold view (`tr_gold.employee_comp`) have **no policies of their own**: ABAC policies can't attach to a metric view, and tags don't flow down to views. They're protected because Unity Catalog applies the policies on the silver tables they read, for the person querying.
-- MAGIC
-- MAGIC | Query | What Anya should get |
-- MAGIC |---|---|
-- MAGIC | Metric view, comp by department and level | Finance only, 46 people. Highest total comp 216,770 (her own) |
-- MAGIC | Gold view, top 5 by total comp | Anya first at 216,770. No CEO (8,000,000) and no Priya |

-- COMMAND ----------

DELETE FROM glb_governance.persona_override WHERE user_name = current_user();
INSERT INTO glb_governance.persona_override VALUES (current_user(), 'people_manager', 'W00030');

-- Metric view: governed comp measures
SELECT department, job_level,
       MEASURE(headcount)      AS headcount,
       round(MEASURE(avg_total_comp), 0) AS avg_total_comp,
       MEASURE(max_total_comp) AS max_total_comp
FROM tr_gold.mv_total_comp
GROUP BY ALL
ORDER BY job_level DESC;

-- COMMAND ----------

-- Gold view: per-employee comp (base + bonus + equity)
SELECT employee_id, full_name, job_title, dept_name, total_comp
FROM tr_gold.employee_comp
ORDER BY total_comp DESC
LIMIT 5;

-- COMMAND ----------

-- MAGIC %md ## Reset, then over to the app
-- MAGIC The next cell removes your demo persona. The **People Insights** app uses the same four policies: every page and every Genie answer runs on behalf of the signed-in user.
-- MAGIC
-- MAGIC https://abac-hr-genie-demo-7474644859656496.aws.databricksapps.com

-- COMMAND ----------

DELETE FROM glb_governance.persona_override WHERE user_name = current_user();
SELECT glb_governance.current_persona() AS my_real_persona;
