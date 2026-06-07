// ==========================================
// ЧАСТИНА 5 — ГРАФОВІ АЛГОРИТМИ ЧЕРЕЗ GDS
// ==========================================

// ------------------------------------------
// 5.1. PageRank на графі фільмів
// ------------------------------------------

// Крок 1: матеріалізуємо ребра фільм-фільм через спільних користувачів
MATCH (m1:Movie)<-[r1:RATED]-(u:User)-[r2:RATED]->(m2:Movie)
WHERE r1.rating >= 4 AND r2.rating >= 4 AND id(m1) < id(m2)
WITH m1, m2, count(u) AS weight
WHERE size([(m1)<-[:RATED]-() | 1]) > 20
  AND size([(m2)<-[:RATED]-() | 1]) > 20
WITH m1, m2, weight
ORDER BY weight DESC
LIMIT 50000
MERGE (m1)-[co:CO_RATED]-(m2)
SET co.weight = weight;

// Крок 2: створюємо проєкцію на основі матеріалізованих ребер
CALL gds.graph.project(
  'movieGraph',
  'Movie',
  { CO_RATED: { orientation: 'UNDIRECTED', properties: 'weight' } }
)
YIELD graphName, nodeCount, relationshipCount;

// Крок 3: Запуск алгоритму PageRank (stream) для отримання Топ-10 фільмів
CALL gds.pageRank.stream('movieGraph', {
  maxIterations: 20,
  dampingFactor: 0.85,
  relationshipWeightProperty: 'weight'
})
YIELD nodeId, score
RETURN gds.util.asNode(nodeId).title AS Title, score AS PageRank_Score
ORDER BY score DESC, Title ASC
LIMIT 10;

// Крок 4: видаляємо проєкцію та тимчасові ребра
CALL gds.graph.drop('movieGraph');
MATCH ()-[co:CO_RATED]-() DELETE co;


// ------------------------------------------
// 5.2. Виявлення спільнот (Louvain)
// ------------------------------------------

// Крок 1: матеріалізуємо ребра користувач-користувач через спільні фільми
MATCH (u1:User)-[r1:RATED]->(m:Movie)<-[r2:RATED]-(u2:User)
WHERE r1.rating >= 4 AND r2.rating >= 4 AND id(u1) < id(u2)
WITH u1, u2, count(m) AS weight
WITH u1, u2, weight
ORDER BY weight DESC
LIMIT 50000
MERGE (u1)-[sim:SIMILAR]-(u2)
SET sim.weight = weight;

// Крок 2: створюємо проєкцію
CALL gds.graph.project(
  'userSimilarity',
  'User',
  { SIMILAR: { orientation: 'UNDIRECTED', properties: 'weight' } }
)
YIELD graphName, nodeCount, relationshipCount;

// Крок 3: Запуск алгоритму Louvain (mutate) для запису кластерів у проєкцію
CALL gds.louvain.mutate('userSimilarity', {
  relationshipWeightProperty: 'weight',
  mutateProperty: 'communityId'
})
YIELD communityCount, modularity;

// Крок 4: Запис результатів (communityId) назад у базу даних
CALL gds.graph.nodeProperties.write('userSimilarity', ['communityId']);

// Крок 5: Запит для аналізу кластерів (10 найбільших) та їхніх популярних жанрів
MATCH (u:User)-[r:RATED]->(m:Movie)-[:HAS_GENRE]->(g:Genre)
WHERE u.communityId IS NOT NULL AND r.rating >= 4
WITH u.communityId AS Community_ID, g.name AS Genre, count(r) AS Genre_Count
WITH Community_ID, Genre, Genre_Count
ORDER BY Community_ID, Genre_Count DESC
WITH Community_ID, collect(Genre)[0..3] AS Top_Genres, sum(Genre_Count) AS Total_Ratings
ORDER BY Total_Ratings DESC
LIMIT 10
RETURN Community_ID, Top_Genres, Total_Ratings AS Community_Activity_Score;

// Крок 6: видаляємо проєкцію та тимчасові ребра
CALL gds.graph.drop('userSimilarity');
MATCH ()-[sim:SIMILAR]-() DELETE sim;
MATCH (u:User) REMOVE u.communityId;


// ------------------------------------------
// 5.3. Найкоротший шлях між користувачами
// ------------------------------------------

// Перестворення графа (Кроки 1 та 2 з попереднього завдання)
MATCH (u1:User)-[r1:RATED]->(m:Movie)<-[r2:RATED]-(u2:User)
WHERE r1.rating >= 4 AND r2.rating >= 4 AND id(u1) < id(u2)
WITH u1, u2, count(m) AS weight
WITH u1, u2, weight
ORDER BY weight DESC
LIMIT 50000
MERGE (u1)-[sim:SIMILAR]-(u2)
SET sim.weight = weight;

CALL gds.graph.project(
  'userGraph',
  'User',
  { SIMILAR: { orientation: 'UNDIRECTED', properties: 'weight' } }
)
YIELD graphName, nodeCount, relationshipCount;

// Крок 3: Запуск алгоритму Дейкстри для пошуку найкоротшого шляху (наприклад, userId=17 та userId=97)
MATCH (source:User {userId: 17}), (target:User {userId: 97})
CALL gds.shortestPath.dijkstra.stream('userGraph', {
  sourceNode: source,
  targetNode: target,
  relationshipWeightProperty: 'weight'
})
YIELD index, sourceNode, targetNode, totalCost, nodeIds, costs, path
RETURN
  gds.util.asNode(sourceNode).userId AS Source_User,
  gds.util.asNode(targetNode).userId AS Target_User,
  totalCost AS Total_Distance,
  [nodeId IN nodeIds | gds.util.asNode(nodeId).userId] AS User_Path;

// Крок 4. Скористаємося алгоритмом Дейкстри для відповіді на теоретичні питання:

// 4.1. Наскільки «тісний світ» у цьому датасеті? Спробуйте кілька пар користувачів.

// 4.1.1. Наївно візьмемо випадкових користувачів:
MATCH (u1:User), (u2:User)
WHERE id(u1) < id(u2)
WITH u1, u2, rand() AS r
ORDER BY r
LIMIT 10
MATCH p = shortestPath((u1)-[:SIMILAR*]-(u2))
RETURN u1.userId AS Source, u2.userId AS Target, length(p) AS Path_Length;

// 4.1.2. Порахуємо, скільки в базі користувачів, які мають хоча б одне ребро SIMILAR, а скільки — повністю ізольованих (через наш LIMIT 50000 на етапі створення)
MATCH (u:User)
WITH u, COUNT { (u)-[:SIMILAR]-() } AS degree
RETURN 
    CASE WHEN degree > 0 THEN 'Connected (Has Links)' ELSE 'Isolated (0 Links)' END AS Status,
    count(u) AS Total_Users;

// 4.1.3. Перевіримо, чи утворюють користувачі один суцільний "острів", чи розбиті на кілька дрібніших груп.
// Для цього ми знайдемо найактивнішого користувача і порахуємо всіх, до кого він може дотягнутися.
// 1. Знаходимо користувача з найбільшою кількістю зв'язків
MATCH (start:User)-[r:SIMILAR]-()
WITH start, count(r) AS degree
ORDER BY degree DESC
LIMIT 1
// 2. Рахуємо розмір його "острова" за допомогою оптимізованого обходу APOC
CALL apoc.path.subgraphNodes(start, {
    relationshipFilter: 'SIMILAR'
})
YIELD node
RETURN 
    start.userId AS Hub_User, 
    degree AS Hub_Direct_Connections,
    count(node) AS Island_Size;


// 4.2. Яка середня довжина шляху? Чи підтверджується гіпотеза «шести рукостискань»?
// Зробимо приблизний розрахунок
MATCH (u:User)
WHERE COUNT { (u)-[:SIMILAR]-() } > 0
WITH collect(u) AS core_users
UNWIND core_users AS u1
UNWIND core_users AS u2
WITH u1, u2 WHERE id(u1) < id(u2)
WITH u1, u2, rand() AS r
ORDER BY r
LIMIT 1000
MATCH p = shortestPath((u1)-[:SIMILAR*]-(u2))
RETURN round(avg(length(p)), 2) AS Average_Path_Length;

// Крок 5: Видалення
CALL gds.graph.drop('userGraph');
MATCH ()-[sim:SIMILAR]-() DELETE sim;