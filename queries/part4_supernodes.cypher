// ==========================================
// ЧАСТИНА 4 — ВИЯВЛЕННЯ СУПЕРВУЗЛІВ
// ==========================================

// Крок 1. Знайти топ-10 вузлів з найбільшою загальною кількістю ребер
MATCH (n)
WITH n, COUNT { (n)--() } AS degree
ORDER BY degree DESC
LIMIT 10
RETURN labels(n) AS Node_Type, 
       coalesce(n.title, n.name, toString(n.userId)) AS Node_Name, 
       degree AS Total_Connections;

// Крок 2: Аналіз жанрових супервузлів
MATCH (g:Genre)
WITH g, COUNT { (g)--() } AS degree
ORDER BY degree DESC
RETURN g.name AS Genre_Name, degree AS Total_Connections;