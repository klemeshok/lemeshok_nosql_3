// ==========================================
// БАЗОВІ ЗАПИТИ
// ==========================================

// Запит 1. Знайти всі фільми жанру «Thriller» із середнім рейтингом вище 4.0
MATCH (m:Movie)-[:HAS_GENRE]->(g:Genre {name: 'Thriller'})
MATCH ()-[r:RATED]->(m)
WITH m, avg(r.rating) AS avgRating
WHERE avgRating > 4.0
RETURN m.title AS Title, m.year AS Year, avgRating AS Average_Rating
ORDER BY avgRating DESC;


// Запит 2. Знайти користувачів, які поставили оцінку 5 більш ніж 50 фільмам
MATCH (u:User)-[r:RATED]->(m:Movie)
WHERE r.rating = 5
WITH u, count(m) AS fiveStarCount
WHERE fiveStarCount > 50
RETURN u.userId AS User_ID, u.age AS Age, fiveStarCount AS Total_5_Star_Ratings
ORDER BY fiveStarCount DESC;


// ==========================================
// ЗАПИТИ СЕРЕДНЬОГО РІВНЯ
// ==========================================

// Запит 3. Знайти фільми, які обидва користувачі (userId=1 і userId=2) оцінили високо (рейтинг >= 4)
MATCH (u1:User {userId: 1})-[r1:RATED]->(m:Movie)<-[r2:RATED]-(u2:User {userId: 2})
WHERE r1.rating >= 4 AND r2.rating >= 4
RETURN m.title AS Title, r1.rating AS User1_Rating, r2.rating AS User2_Rating
ORDER BY m.year DESC;


// Запит 4. Знайти жанри, чиї фільми стабільно отримують високі оцінки — середній рейтинг і кількість оцінок
MATCH (g:Genre)<-[:HAS_GENRE]-(m:Movie)<-[r:RATED]-()
WITH g, avg(r.rating) AS avgGenreRating, count(r) AS totalRatings
WHERE totalRatings > 1000
RETURN g.name AS Genre, avgGenreRating AS Average_Rating, totalRatings AS Total_Ratings
ORDER BY avgGenreRating DESC;


// ==========================================
// СКЛАДНІ ЗАПИТИ
// ==========================================

// Запит 5. Рекомендація: для заданого користувача знайти фільми, які він ще не дивився, але високо оцінили користувачі з подібними смаками
// (Використовуємо userId=1 для прикладу)
MATCH (target:User {userId: 1})-[r1:RATED]->(sharedMovie:Movie)<-[r2:RATED]-(similarUser:User)
WHERE r1.rating >= 4 AND r2.rating >= 4
WITH target, similarUser, count(sharedMovie) AS similarityScore
WHERE similarityScore > 5 
MATCH (similarUser)-[r3:RATED]->(recommendedMovie:Movie)
WHERE r3.rating >= 4 
  AND NOT (target)-[:RATED]->(recommendedMovie) 
WITH recommendedMovie, sum(similarityScore) AS totalScore, count(similarUser) AS numRecommenders
WHERE numRecommenders >= 3 
RETURN recommendedMovie.title AS Recommended_Movie, totalScore AS Recommendation_Score, numRecommenders AS Number_of_Recommenders
ORDER BY totalScore DESC
LIMIT 10;


// Запит 6. Знайти найкоротший ланцюжок зв’язку між двома користувачами через спільні фільми
// (Використовуємо userId=1 та userId=100 для прикладу)
MATCH (u1:User {userId: 1}), (u2:User {userId: 100})
MATCH path = shortestPath((u1)-[:RATED*]-(u2))
RETURN path, length(path) AS path_length;