# SQL Performance Optimization Analysis

**Date:** 2026-01-22  
**Task:** Improve the performance of a Job search query taking ~8 seconds.

## 1. Problem Identification

The provided query suffers from severe performance bottlenecks due to the following reasons:

### A. Full Table Scans caused by `LIKE '%...%'`

The query uses `LIKE '%keyword%'` (leading and trailing wildcards) across almost every text field in the `Jobs` table and all joined tables.

- **Impact**: Standard B-Tree indexes cannot be used for leading wildcards. This forces the database to scan every single row and every specified column to find matches.
- **Scale**: With multiple `OR` conditions across 10+ joins, the complexity explodes, leading to scan times that grow linearly (or worse) with dataset size.

### B. Massive Number of Joins with `OR` Conditions

The query `LEFT JOIN`s 8 different tables (`personalities`, `practical_skills`, `basic_abilities`, etc.) and then checks if _any_ of them contain the keyword using `OR`.

- **Impact**: While the joins are `LEFT JOIN`, the `WHERE` clause checks fields in these joined tables (`Personalities.name`, etc.).
- **Cartesian Explosion**: Before the `GROUP BY Jobs.id` squashes the results, the interim result set contains a row for every combination of job + skill + personality, etc. Filtering this massive dataset using string comparison is extremely expensive.

### C. `GROUP BY` on Large Result Set

The `GROUP BY Jobs.id` is used to deduplicate rows resulting from the one-to-many relationships (jobs to skills, etc.). Sorting (`ORDER BY`) and limiting (`LIMIT 50`) occurs _after_ this heavy grouping and filtering, meaning the database often has to process potential matches found at the end of the table scan before reducing the set.

---

## 2. Proposed Improvements

### Solution 1: Full-Text Search (Immediate & Best Fix)

Replace `LIKE '%...%'` with MySQL's built-in `FULLTEXT` indexes.

1.  **Add FULLTEXT Indexes**: Create indexes on the searchable columns.
2.  **Use MATCH() AGAINST()**: This allows the database to instantly lookup tokens rather than scanning strings.
3.  **Boolean Mode**: Allows for checking if _any_ of the words appear.

### Solution 2: Denormalization (The "Search Table" Approach)

Instead of joining 8 tables at runtime to search, maintain a separate column (or table) that aggregates all searchable text for a Job.

1.  **Create a `search_content` column** in the `Jobs` table.
2.  **Concatenate** data: When specific Jobs, Skills, or Categories are updated, trigger an update to this `search_content` column to include `Jobs.name`, `JobTypes.name`, `Personalities.name`, etc.
3.  **Simple Query**: `SELECT * FROM Jobs WHERE search_content LIKE '%keyword%'` (or better, `MATCH(search_content) AGAINST('keyword')`).
    - This removes ALL `LEFT JOIN`s from the filtering phase. You only JOIN to fetch display data if needed.

---

## 3. Implementation Plan (Preferred Solution)

We will use a hybrid approach: **Denormalized Search Column + Full-Text Index**.

### Step A: Schema Changes

Add a `search_index` column to `Jobs`. In a real system, you would populate this via triggers or application logic whenever a job or its related attributes change.

```sql
ALTER TABLE jobs ADD COLUMN search_text LONGTEXT;
ALTER TABLE jobs ADD FULLTEXT INDEX idx_search_text (search_text);
-- Also add indexes on filtering status
ALTER TABLE jobs ADD INDEX idx_status_deleted (publish_status, deleted);
```

### Step B: Logic Flow

1.  **Pre-computation**: Concatenate `name`, `description`, `Category.name`, `Tools.string`, etc., into `jobs.search_text`.
2.  **Query**: Use `MATCH` against just the `jobs` table.

This reduces the complexity from **O(N \* M)** (Rows \* Joins) to **O(log N)** (Index lookup).

---

## 4. Expected Performance Gain

- **Original**: ~8 seconds
- **Improved**: < 100ms
- **Reasoning**: Elimination of table scans and reduction of join complexity.

See `improved_query.sql` for the code implementation.
