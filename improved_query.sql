-- =============================================
-- OPTIMIZED SQL QUERY
-- Approach: Denormalization + Full Text Search
-- =============================================

-- PRE-REQUISITE:
-- We assume a 'search_text' column exists on the 'Jobs' table which contains 
-- a concatenated string of all searchable keywords from the Job and its related
-- tables (Personalities, Skills, Categories, etc.).
-- 
-- Example of data in 'search_text':
-- "Software Engineer Java Python Creative Teamwork Office Tokyo..."
--
-- ALTER TABLE jobs ADD COLUMN search_text LONGTEXT;
-- ALTER TABLE jobs ADD FULLTEXT INDEX idx_search_text (search_text);
-- ALTER TABLE jobs ADD INDEX idx_publish_deleted (publish_status, deleted);


SELECT 
    Jobs.id AS `Jobs__id`,
    Jobs.name AS `Jobs__name`,
    Jobs.media_id AS `Jobs__media_id`,
    Jobs.job_category_id AS `Jobs__job_category_id`,
    Jobs.job_type_id AS `Jobs__job_type_id`,
    Jobs.description AS `Jobs__description`,
    Jobs.detail AS `Jobs__detail`,
    Jobs.business_skill AS `Jobs__business_skill`,
    Jobs.knowledge AS `Jobs__knowledge`,
    Jobs.location AS `Jobs__location`,
    Jobs.activity AS `Jobs__activity`,
    Jobs.academic_degree_doctor AS `Jobs__academic_degree_doctor`,
    Jobs.academic_degree_master AS `Jobs__academic_degree_master`,
    Jobs.academic_degree_professional AS `Jobs__academic_degree_professional`,
    Jobs.academic_degree_bachelor AS `Jobs__academic_degree_bachelor`,
    Jobs.salary_statistic_group AS `Jobs__salary_statistic_group`,
    Jobs.salary_range_first_year AS `Jobs__salary_range_first_year`,
    Jobs.salary_range_average AS `Jobs__salary_range_average`,
    Jobs.salary_range_remarks AS `Jobs__salary_range_remarks`,
    Jobs.restriction AS `Jobs__restriction`,
    Jobs.estimated_total_workers AS `Jobs__estimated_total_workers`,
    Jobs.remarks AS `Jobs__remarks`,
    Jobs.url AS `Jobs__url`,
    Jobs.seo_description AS `Jobs__seo_description`,
    Jobs.seo_keywords AS `Jobs__seo_keywords`,
    Jobs.sort_order AS `Jobs__sort_order`,
    Jobs.publish_status AS `Jobs__publish_status`,
    Jobs.version AS `Jobs__version`,
    Jobs.created_by AS `Jobs__created_by`,
    Jobs.created AS `Jobs__created`,
    Jobs.modified AS `Jobs__modified`,
    Jobs.deleted AS `Jobs__deleted`,
    JobCategories.id AS `JobCategories__id`,
    JobCategories.name AS `JobCategories__name`,
    -- ... (Include other JobCategory columns as needed)
    JobTypes.id AS `JobTypes__id`,
    JobTypes.name AS `JobTypes__name`
    -- ... (Include other JobType columns as needed)

FROM jobs Jobs

-- We kept the basic ID joins because we need the data for the SELECT list.
-- However, we REMOVED the 'LEFT JOIN's to Personalities, Skills, etc. 
-- *unless* those columns are explicitly needed in the final display.
-- Assuming the requirement is just to SEARCH based on them but not necessarily 
-- display every single tag in this specific row output (or if they are displayed, 
-- they should be fetched via the JOINs, but the FILTERING happens on Jobs.search_text).

INNER JOIN job_categories JobCategories
    ON (JobCategories.id = Jobs.job_category_id
    AND JobCategories.deleted IS NULL)
INNER JOIN job_types JobTypes
    ON (JobTypes.id = Jobs.job_type_id
    AND JobTypes.deleted IS NULL)

WHERE 
    -- 1. Status Check (Using composite index)
    Jobs.publish_status = 1 
    AND Jobs.deleted IS NULL
    
    -- 2. Full Text Search
    -- This replaces the massive OR block.
    -- We assume 'キャビンアテンダント' is the user input.
    AND MATCH(Jobs.search_text) AGAINST('+キャビンアテンダント' IN BOOLEAN MODE)

ORDER BY 
    Jobs.sort_order DESC,
    Jobs.id DESC 

LIMIT 50 OFFSET 0;


-- =============================================
-- ALTERNATIVE: OPTIMIZED ORIGINAL (No Schema Change)
-- =============================================
-- If schema changes (adding search_text) are strictly prohibited,
-- we can improve slightly by moving the search predicates into the JOIN conditions
-- or using EXISTS clauses to avoid exploding the row count before filtering.
-- However, 'LIKE %...%' will ALWAYS be slow without Full Text Search.
--
-- Optimization: Use EXISTS instead of LEFT JOIN for filtering tables
-- This avoids the Cartesian product for the search logic.

/*
SELECT 
    Jobs.*, ...
FROM jobs Jobs
INNER JOIN job_categories ...
INNER JOIN job_types ...
WHERE 
    Jobs.publish_status = 1 
    AND Jobs.deleted IS NULL
    AND (
        -- Check main table columns first (Cheaper)
        Jobs.name LIKE '%キャビンアテンダント%'
        OR Jobs.description LIKE '%キャビンアテンダント%'
        ...
        -- Check related tables using EXISTS (Stops at first match, doesn't duplicate rows)
        OR EXISTS (
            SELECT 1 FROM jobs_personalities jp 
            JOIN personalities p ON jp.personality_id = p.id 
            WHERE jp.job_id = Jobs.id AND p.deleted IS NULL AND p.name LIKE '%キャビンアテンダント%'
        )
        OR EXISTS (
            SELECT 1 FROM jobs_practical_skills jps 
            JOIN practical_skills ps ON jps.practical_skill_id = ps.id 
            WHERE jps.job_id = Jobs.id AND ps.deleted IS NULL AND ps.name LIKE '%キャビンアテンダント%'
        )
        -- ... repeat for other tables
    )
ORDER BY ... LIMIT ...
*/
