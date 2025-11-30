-- ------------------------------------------------------------
-- WORLD LAYOFFS – EXPLORATORY DATA ANALYSIS (EDA)
-- Using cleaned dataset: layoffs_staging2
-- ------------------------------------------------------------

-- Preview dataset
SELECT *
FROM layoffs_staging2;

-- ------------------------------------------------------------
-- BASIC METRICS
-- ------------------------------------------------------------

-- Maximum number of layoffs in a single event
SELECT MAX(total_laid_off)
FROM layoffs_staging2;

-- Maximum layoffs & maximum percentage laid off
SELECT MAX(total_laid_off), MAX(percentage_laid_off)
FROM layoffs_staging2;

-- Companies where 100% of employees were laid off
SELECT *
FROM layoffs_staging2
WHERE percentage_laid_off = 1
ORDER BY total_laid_off DESC;

-- ------------------------------------------------------------
-- COMPANY-WISE ANALYSIS
-- ------------------------------------------------------------

-- Total layoffs by company (descending)
SELECT company, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY company
ORDER BY 2 DESC;

-- ------------------------------------------------------------
-- DATE RANGE OF THE DATA
-- ------------------------------------------------------------

-- Earliest & latest recorded layoff dates
SELECT MIN(`date`), MAX(`date`)
FROM layoffs_staging2;

-- ------------------------------------------------------------
-- INDUSTRY ANALYSIS
-- ------------------------------------------------------------

-- Total layoffs by industry
SELECT industry, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY industry
ORDER BY 2 DESC;

-- ------------------------------------------------------------
-- COUNTRY ANALYSIS
-- ------------------------------------------------------------

-- Total layoffs by country
SELECT country, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY country
ORDER BY 2 DESC;

-- ------------------------------------------------------------
-- DAILY LAYOFF TRENDS
-- ------------------------------------------------------------

-- Total layoffs per date
SELECT `date`, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY `date`
ORDER BY 1 DESC;

-- ------------------------------------------------------------
-- YEARLY LAYOFF TRENDS
-- ------------------------------------------------------------

-- Total layoffs per year
SELECT YEAR(`date`), SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY YEAR(`date`)
ORDER BY 1 DESC;

-- ------------------------------------------------------------
-- FUNDING STAGE ANALYSIS
-- ------------------------------------------------------------

-- Layoffs by stage (ordered by total)
SELECT Stage, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY Stage
ORDER BY 2 DESC;

-- Stage analysis (alphabetical order)
SELECT Stage, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY Stage
ORDER BY 1 ASC;

-- ------------------------------------------------------------
-- ROLLING TOTAL OF LAYOFFS
-- ------------------------------------------------------------

-- Layoffs by month
SELECT SUBSTRING(`date`, 6, 2) AS `MONTH`, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY `MONTH`;

-- Layoffs grouped by year-month (YYYY-MM)
SELECT SUBSTRING(`date`, 1, 7) AS `YEAR_MONTH`, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY `YEAR_MONTH`
ORDER BY 1 ASC;

-- Ensure null dates are excluded
SELECT SUBSTRING(`date`, 1, 7) AS `YEAR_MONTH`, SUM(total_laid_off)
FROM layoffs_staging2
WHERE `date` IS NOT NULL
GROUP BY `YEAR_MONTH`
ORDER BY 1 ASC;

-- Rolling cumulative layoffs over time
WITH Rolling_Total AS (
    SELECT SUBSTRING(`date`, 1, 7) AS `YEAR_MONTH`,
           SUM(total_laid_off) AS total_off
    FROM layoffs_staging2
    WHERE `date` IS NOT NULL
    GROUP BY `YEAR_MONTH`
    ORDER BY 1 ASC
)
SELECT YEAR_MONTH, total_off,
       SUM(total_off) OVER(ORDER BY YEAR_MONTH) AS rolling_total
FROM Rolling_Total;

-- ------------------------------------------------------------
-- COMPANY-YEAR ANALYSIS
-- ------------------------------------------------------------

-- Total layoffs by company (reference)
SELECT company, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY company
ORDER BY 2 DESC;

-- Total layoffs by company per year
SELECT company, YEAR(`date`) AS `Year`, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY company, `Year`
ORDER BY 3 DESC;

-- Create CTE summarizing layoffs per company per year
WITH Company_Year (Company, Years, Total_Laid_Off) AS (
    SELECT company, YEAR(`date`) AS `Year`, SUM(total_laid_off)
    FROM layoffs_staging2
    GROUP BY company, `Year`
)
SELECT *
FROM Company_Year;

-- Add ranking based on layoffs per year (highest first)
WITH Company_Year (Company, Years, Total_Laid_Off) AS (
    SELECT company, YEAR(`date`) AS `Year`, SUM(total_laid_off)
    FROM layoffs_staging2
    GROUP BY company, `Year`
)
SELECT *,
DENSE_RANK() OVER (
    PARTITION BY Years ORDER BY Total_Laid_Off DESC
) AS Ranking
FROM Company_Year
WHERE Years IS NOT NULL
ORDER BY Ranking ASC;

-- ------------------------------------------------------------
-- TOP 5 COMPANIES WITH MOST LAYOFFS EACH YEAR
-- ------------------------------------------------------------

WITH Company_Year (Company, Years, Total_Laid_Off) AS (
    SELECT company, YEAR(`date`) AS `Year`, SUM(total_laid_off)
    FROM layoffs_staging2
    GROUP BY company, `Year`
),
Company_Year_Rank AS (
    SELECT *,
           DENSE_RANK() OVER (
               PARTITION BY Years ORDER BY Total_Laid_Off DESC
           ) AS Ranking
    FROM Company_Year
    WHERE Years IS NOT NULL
)
SELECT *
FROM Company_Year_Rank
WHERE Ranking <= 5;

/* --------------------------------------------------------------
   Monthly Layoffs + Month-over-Month Percentage Change
   -------------------------------------------------------------- */

-- Aggregate total layoffs per month
WITH monthly AS (
    SELECT DATE_FORMAT(`date`, '%Y-%m') AS month,
           SUM(total_laid_off) AS total_off
    FROM layoffs_staging2
    GROUP BY month
),

-- Compute previous month’s total using LAG()
pct_change AS (
    SELECT month, total_off,
           LAG(total_off) OVER (ORDER BY month) AS prev_month
    FROM monthly
)

-- Calculate MoM % change
SELECT month, total_off,
       ROUND((total_off - prev_month) / prev_month * 100, 2) AS pct_change
FROM pct_change
WHERE month IS NOT NULL;



/* --------------------------------------------------------------
   Quarterly Layoff Totals
   -------------------------------------------------------------- */

SELECT CONCAT(YEAR(`date`), '-Q', QUARTER(`date`)) AS quarter,
       SUM(total_laid_off)
FROM layoffs_staging2
WHERE CONCAT(YEAR(`date`), '-Q', QUARTER(`date`)) IS NOT NULL
GROUP BY quarter
ORDER BY quarter;



/* --------------------------------------------------------------
   Number of Layoff Events Per Company
   (How many times each company had a layoff)
   -------------------------------------------------------------- */

SELECT company, COUNT(*) AS layoff_events
FROM layoffs_staging2
GROUP BY company
ORDER BY layoff_events DESC;



/* --------------------------------------------------------------
   Average Layoff Size Per Company
   -------------------------------------------------------------- */

SELECT company,
       AVG(total_laid_off) AS avg_laid_off
FROM layoffs_staging2
GROUP BY company
ORDER BY avg_laid_off DESC;



/* --------------------------------------------------------------
   Yearly Layoff Summary Per Company
   -------------------------------------------------------------- */

WITH summary AS (
    SELECT company, YEAR(`date`) AS yr,
           SUM(total_laid_off) AS total_off
    FROM layoffs_staging2
    GROUP BY company, yr
)
SELECT *
FROM summary
ORDER BY company, yr;



/* --------------------------------------------------------------
   Average Layoffs Per Company (Normalized by Industry)
   Identifies industries with highest layoff intensity
   -------------------------------------------------------------- */

SELECT industry,
       SUM(total_laid_off) / COUNT(DISTINCT company) AS layoffs_per_company
FROM layoffs_staging2
GROUP BY industry
ORDER BY layoffs_per_company DESC;



/* --------------------------------------------------------------
   First Recorded Layoff in Each Industry
   -------------------------------------------------------------- */

SELECT industry, MIN(`date`) AS first_layoff
FROM layoffs_staging2
GROUP BY industry
ORDER BY first_layoff;



/* --------------------------------------------------------------
   Year-over-Year Layoff Change by Country
   (Shows which countries are worsening or improving)
   -------------------------------------------------------------- */

WITH country_year AS (
    SELECT country,
           YEAR(`date`) AS yr,
           SUM(total_laid_off) AS total_off
    FROM layoffs_staging2
    GROUP BY country, yr
),
cy_change AS (
    SELECT country, yr, total_off,
           LAG(total_off) OVER (PARTITION BY country ORDER BY yr) AS prev_yr
    FROM country_year
)

SELECT country, yr, total_off,
       ROUND((total_off - prev_yr) / prev_yr * 100, 2) AS pct_change
FROM cy_change
WHERE ROUND((total_off - prev_yr) / prev_yr * 100, 2) IS NOT NULL;



/* --------------------------------------------------------------
   Average Layoff Size by Funding Stage
   -------------------------------------------------------------- */

SELECT stage,
       AVG(total_laid_off) AS avg_off_event
FROM layoffs_staging2
GROUP BY stage
ORDER BY avg_off_event DESC;



/* --------------------------------------------------------------
   Total Layoffs by Year for Each Funding Stage
   -------------------------------------------------------------- */

SELECT YEAR(`date`) AS yr, stage,
       SUM(total_laid_off) AS total
FROM layoffs_staging2
WHERE `date` IS NOT NULL
GROUP BY yr, stage
ORDER BY yr, total DESC;



/* --------------------------------------------------------------
   Companies With 100% Layoffs (Complete Shutdown Events)
   -------------------------------------------------------------- */

SELECT company, location, `date`, total_laid_off
FROM layoffs_staging2
WHERE percentage_laid_off = 1
ORDER BY total_laid_off DESC;



/* --------------------------------------------------------------
   Average Percentage of Workforce Laid Off by Industry
   -------------------------------------------------------------- */

SELECT industry,
       ROUND(AVG(percentage_laid_off * 100), 2) AS avg_percent_laid_off
FROM layoffs_staging2
GROUP BY industry
ORDER BY avg_percent_laid_off DESC;



/* --------------------------------------------------------------
   Country + Industry Breakdown of Total Layoffs
   -------------------------------------------------------------- */

SELECT country, industry, SUM(total_laid_off)
FROM layoffs_staging2
GROUP BY country, industry
ORDER BY country, SUM(total_laid_off) DESC;



/* --------------------------------------------------------------
   Industry → Company Ranking by Total Layoffs
   -------------------------------------------------------------- */

SELECT industry, company, SUM(total_laid_off)
FROM layoffs_staging2
WHERE industry IS NOT NULL
GROUP BY industry, company
ORDER BY industry, SUM(total_laid_off) DESC;



/* --------------------------------------------------------------
   Yearly Layoff Totals by Funding Stage
   (Shows stages most affected each year)
   -------------------------------------------------------------- */

SELECT stage,
       YEAR(`date`) AS yr,
       SUM(total_laid_off)
FROM layoffs_staging2
WHERE stage IS NOT NULL AND YEAR(`date`) IS NOT NULL
GROUP BY stage, yr
ORDER BY stage, yr;
