-- ------------------------------------------------------------
-- DATA CLEANING WORKFLOW FOR world_layoffs.layoffs
-- Steps:
-- 1. Remove duplicates
-- 2. Standardize data formats / values
-- 3. Handle NULL or blank values
-- 4. Remove unnecessary rows / columns
-- ------------------------------------------------------------

USE world_layoffs;

SELECT * FROM layoffs;

-- ------------------------------------------------------------
-- STEP 1: CREATE A STAGING TABLE (to work safely on a copy)
-- ------------------------------------------------------------

CREATE TABLE layoffs_staging LIKE layoffs;

-- Confirm structure
SELECT * FROM layoffs_staging;

-- Copy data into staging table
INSERT layoffs_staging
SELECT * FROM layoffs;

-- ------------------------------------------------------------
-- IDENTIFY DUPLICATES USING ROW_NUMBER()
-- ------------------------------------------------------------

SELECT *,
ROW_NUMBER() OVER(
    PARTITION BY company, location, industry, total_laid_off, 
                 percentage_laid_off, `date`, stage, country, 
                 funds_raised_millions
) AS row_num
FROM layoffs_staging;

-- CTE to isolate duplicate rows (row_num > 1)
WITH duplicate_cte AS (
    SELECT *,
    ROW_NUMBER() OVER(
        PARTITION BY company, location, industry, total_laid_off, 
                     percentage_laid_off, `date`, stage, country, 
                     funds_raised_millions
    ) AS row_num
    FROM layoffs_staging
)
SELECT *
FROM duplicate_cte
WHERE row_num > 1;

-- Check specific companies that may have suspected duplicates
SELECT * FROM layoffs_staging WHERE company = 'Casper';

-- ------------------------------------------------------------
-- CREATE SECOND STAGING TABLE WITH ADDITIONAL row_num COLUMN
-- ------------------------------------------------------------

CREATE TABLE `layoffs_staging2` (
  `company` text,
  `location` text,
  `industry` text,
  `total_laid_off` int DEFAULT NULL,
  `percentage_laid_off` text,
  `date` text,
  `stage` text,
  `country` text,
  `funds_raised_millions` int DEFAULT NULL,
  `row_num` INT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

SELECT * FROM layoffs_staging2;

-- Insert data + generated row_num
INSERT INTO layoffs_staging2
SELECT *,
ROW_NUMBER() OVER(
    PARTITION BY company, location, industry, total_laid_off, 
                 percentage_laid_off, `date`, stage, country, 
                 funds_raised_millions
) AS row_num
FROM layoffs_staging;

-- Check duplicates again
SELECT *
FROM layoffs_staging2
WHERE row_num > 1;

-- Delete duplicates
DELETE
FROM layoffs_staging2
WHERE row_num > 1;

-- Confirm clean data
SELECT * FROM layoffs_staging2;

-- ------------------------------------------------------------
-- STEP 2: STANDARDIZING TEXT VALUES (trimming, fixing categories)
-- ------------------------------------------------------------

-- Remove unnecessary whitespace from company names
SELECT DISTINCT(company) FROM layoffs_staging2;

UPDATE layoffs_staging2
SET company = TRIM(company);

-- Fix inconsistent industry names (e.g., "Crypto / Blockchain")
SELECT DISTINCT industry
FROM layoffs_staging2
ORDER BY 1;

SELECT * FROM layoffs_staging2 WHERE industry LIKE 'Crypto%';

UPDATE layoffs_staging2
SET industry = 'Crypto'
WHERE industry LIKE 'Crypto%';

-- Standardize country names (e.g., remove trailing periods)
SELECT DISTINCT country
FROM layoffs_staging2
ORDER BY 1;

SELECT DISTINCT country, TRIM(TRAILING '.' FROM country)
FROM layoffs_staging2;

UPDATE layoffs_staging2
SET country = TRIM(TRAILING '.' FROM country)
WHERE country LIKE 'United States%';

-- ------------------------------------------------------------
-- CONVERT DATE FIELD FROM STRING TO ACTUAL DATE FORMAT
-- ------------------------------------------------------------

SELECT `date`, STR_TO_DATE(`date`, '%m/%d/%Y')
FROM layoffs_staging2;

UPDATE layoffs_staging2
SET `date` = STR_TO_DATE(`date`, '%m/%d/%Y');

-- Change type to DATE
ALTER TABLE layoffs_staging2
MODIFY COLUMN `date` DATE;

-- ------------------------------------------------------------
-- STEP 3: HANDLE NULL OR BLANK VALUES
-- ------------------------------------------------------------

-- Identify records where layoff numbers are missing
SELECT *
FROM layoffs_staging2
WHERE total_laid_off IS NULL;

-- Identify entries where both key measures are missing
SELECT *
FROM layoffs_staging2
WHERE total_laid_off IS NULL
  AND percentage_laid_off IS NULL;

-- Identify missing or empty industries
SELECT *
FROM layoffs_staging2
WHERE industry IS NULL
   OR industry = '';

-- Use self-join to infer missing industry from another record of same company
SELECT t1.company, t1.industry AS missing_industry, t2.industry AS correct_industry
FROM layoffs_staging2 t1
JOIN layoffs_staging2 t2 ON t1.company = t2.company
WHERE (t1.industry IS NULL OR t1.industry = '')
  AND t2.industry IS NOT NULL;

-- Convert empty strings to NULL
UPDATE layoffs_staging2
SET industry = NULL
WHERE industry = '';

-- Fill NULL industry using values from matching company rows
UPDATE layoffs_staging2 t1
JOIN layoffs_staging2 t2 ON t1.company = t2.company
SET t1.industry = t2.industry
WHERE t1.industry IS NULL
  AND t2.industry IS NOT NULL;

-- ------------------------------------------------------------
-- STEP 4: REMOVE UNNECESSARY ROWS AND COLUMNS
-- ------------------------------------------------------------

-- Remove rows where both layoff metrics are missing (not useful for analysis)
SELECT *
FROM layoffs_staging2
WHERE total_laid_off IS NULL
  AND percentage_laid_off IS NULL;

DELETE
FROM layoffs_staging2
WHERE total_laid_off IS NULL
  AND percentage_laid_off IS NULL;

-- Drop helper row_num column
ALTER TABLE layoffs_staging2
DROP COLUMN row_num;

-- Final cleaned dataset preview
SELECT * FROM layoffs_staging2;