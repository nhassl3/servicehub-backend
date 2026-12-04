-- Local marketplace fixtures. Run with make generate-data after migrations.
-- Includes 10,000 products, 100 sellers, 2 administrators, and 30 buyers.
-- Buyers and sellers can sign in with the password "ServiceHubDemo26!".
-- Both administrators have randomly generated, undisclosed passwords.

BEGIN;

-- Serialize concurrent seed runs, including inserts into tables with generated keys.
SELECT pg_advisory_xact_lock(410480063539);

INSERT INTO users (uid, username, email, password_hash, full_name, role, is_active, created_at)
VALUES
    ('e96bb6b7-9348-46ae-b00c-000000000001', 'seed_anna', 'anna@example.test',
     '$argon2id$v=19$m=65536,t=3,p=4$gGlCVduXv11oCZdYrTYFZw$WxvBtp8U+1d80i2XvDMd4EsPSi7t0Y+DCxfF8h8jglc',
     'Anna Volkova', 'buyer', true, now() - interval '21 days'),
    ('e96bb6b7-9348-46ae-b00c-000000000002', 'seed_mira', 'mira@example.test',
     '$argon2id$v=19$m=65536,t=3,p=4$MMm1bSOdTcoeLcm4d8qSSA$6gVt3bJ2fyLb9b6An33z0yD7y92ajKmX7EMg3MWVuO0',
     'Mira Chen', 'buyer', true, now() - interval '19 days'),
    ('e96bb6b7-9348-46ae-b00c-000000000003', 'seed_bytecraft', 'bytecraft@example.test',
     '$argon2id$v=19$m=65536,t=3,p=4$VnZ7jCJUTTkArvoTa3UILg$wPv46g0PEZOe6RIItHiFwOrbaVVCN1xhr1aen8Q0th0',
     'Evan Brooks', 'seller', true, now() - interval '28 days'),
    ('e96bb6b7-9348-46ae-b00c-000000000004', 'seed_pixelworks', 'pixelworks@example.test',
     '$argon2id$v=19$m=65536,t=3,p=4$w9jVX+CggdDxRtf9M1dM0Q$MtJZt26llaqicpcOVWr4haUFycrAjL/8VN/dqlNsh/U',
     'Nina Patel', 'seller', true, now() - interval '26 days'),
    ('e96bb6b7-9348-46ae-b00c-000000000005', 'seed_moderator', 'moderator@example.test',
     '$argon2id$v=19$m=65536,t=3,p=4$/FV2HHveH+WR6DjqIHMKjg$zofJ/9gZzXbZW3jD4bZw2jhhH+0RM77WbduUb/vS/Sg',
     'Demo Moderator', 'admin', true, now() - interval '30 days')
ON CONFLICT (uid) DO NOTHING;

INSERT INTO sellers (username, display_name, description, rating, total_sales)
VALUES
    ('seed_bytecraft', 'Bytecraft Studio', 'Data processing tools and integrations', 1.00, 1),
    ('seed_pixelworks', 'Pixelworks Lab', 'Utilities for publishing and media workflows', 0.80, 2)
ON CONFLICT (username) DO NOTHING;

INSERT INTO admins (username, display_name, total_moderation)
VALUES ('seed_moderator', 'Demo Moderator', 9)
ON CONFLICT (username) DO NOTHING;

INSERT INTO products
    (id, seller_id, category_id, title, description, price, tags, status, sales_count, rating, reviews_count, created_at)
SELECT ('e96bb6b7-9348-46ae-b00c-000000000' || p.product_no)::uuid,
       s.id, c.id, p.title, p.description, p.price, string_to_array(p.tags, ','),
       p.status, p.sales_count, p.rating, p.reviews_count, now() - p.age * interval '1 day'
FROM (VALUES
    (101, 'seed_bytecraft', 'scripts', 'CSV Catalog Cleaner',
     'Normalize product CSVs and remove duplicate rows before importing.', 700, 'csv,automation', 'active', 1, 5, 1, 18),
    (102, 'seed_bytecraft', 'api-services', 'Uptime Monitor API',
     'Check endpoint availability and retrieve response time history.', 1200, 'rest,monitoring', 'active', 0, 0, 0, 17),
    (103, 'seed_bytecraft', 'osint', 'Public Dataset Finder',
     'Find open government datasets and export source links.', 450, 'open-data,research', 'active', 0, 0, 0, 16),
    (104, 'seed_bytecraft', 'parsers', 'PDF Table Extractor',
     'Export structured tables from text-based PDFs into CSV.', 1100, 'pdf,csv', 'active', 0, 0, 0, 15),
    (105, 'seed_bytecraft', 'software', 'Log Digest CLI',
     'Summarize application logs by severity and time window.', 800, 'cli,logs', 'draft', 0, 0, 0, 2),
    (106, 'seed_pixelworks', 'software', 'Image Optimizer',
     'Batch-resize images and convert them to WebP for publishing.', 450, 'images,webp', 'active', 2, 4, 1, 14),
    (107, 'seed_pixelworks', 'general', 'JSON Schema Review',
     'Get feedback on a JSON schema and a set of validation examples.', 950, 'json,validation', 'active', 0, 0, 0, 13),
    (108, 'seed_pixelworks', 'scripts', 'Markdown Link Checker',
     'Detect broken documentation links and export a report.', 600, 'markdown,documentation', 'active', 0, 0, 0, 12),
    (109, 'seed_pixelworks', 'parsers', 'RSS to JSON',
     'Convert public RSS feeds into a normalized JSON format.', 400, 'rss,json', 'active', 0, 0, 0, 11),
    (110, 'seed_pixelworks', 'api-services', 'Webhook Sandbox',
     'Inspect sample webhook payloads in a disposable workspace.', 1000, 'webhooks,testing', 'inactive', 0, 0, 0, 10)
) AS p(product_no, username, category, title, description, price, tags, status, sales_count, rating, reviews_count, age)
JOIN sellers s ON s.username = p.username
JOIN categories c ON c.slug = p.category
ON CONFLICT (id) DO NOTHING;

-- Checkout looks up the moderator to credit the commission.
INSERT INTO moderation (admin_id, product_id, status, reason, created_at, updated_at)
SELECT a.id, p.id, p.status,
       CASE WHEN p.status = 'inactive' THEN 'Add usage documentation before resubmitting.' ELSE '' END,
       p.created_at, p.created_at
FROM admins a
CROSS JOIN products p
WHERE a.username = 'seed_moderator'
  AND p.id BETWEEN 'e96bb6b7-9348-46ae-b00c-000000000101' AND 'e96bb6b7-9348-46ae-b00c-000000000110'
  AND p.status IN ('active', 'inactive')
ON CONFLICT (product_id) DO NOTHING;

WITH seed_orders (order_no, username, status, age) AS (
    VALUES (201, 'seed_anna', 'delivered', 8),
           (202, 'seed_mira', 'paid', 4),
           (203, 'seed_anna', 'pending', 2),
           (204, 'seed_mira', 'cancelled', 1)
), seed_items (order_no, product_no, quantity, unit_price) AS (
    VALUES (201, 101, 1, 700),
           (202, 106, 2, 450),
           (203, 102, 1, 1200),
           (203, 109, 2, 400),
           (204, 107, 1, 950)
), new_orders AS (
    INSERT INTO orders (id, username, status, total_amount, created_at, updated_at)
    SELECT ('e96bb6b7-9348-46ae-b00c-000000000' || o.order_no)::uuid,
           o.username, o.status, sum(i.quantity * i.unit_price),
           now() - o.age * interval '1 day', now() - o.age * interval '1 day'
    FROM seed_orders o
    JOIN seed_items i USING (order_no)
    GROUP BY o.order_no, o.username, o.status, o.age
    ON CONFLICT (id) DO NOTHING
    RETURNING id
)
INSERT INTO order_items (order_id, product_id, quantity, unit_price)
SELECT o.id, ('e96bb6b7-9348-46ae-b00c-000000000' || i.product_no)::uuid, i.quantity, i.unit_price
FROM seed_items i
JOIN new_orders o ON o.id = ('e96bb6b7-9348-46ae-b00c-000000000' || i.order_no)::uuid;

INSERT INTO reviews (product_id, username, rating, comment, created_at)
VALUES
    ('e96bb6b7-9348-46ae-b00c-000000000101', 'seed_anna', 5,
     'Cleaned up a catalog with several thousand rows before import.', now() - interval '6 days'),
    ('e96bb6b7-9348-46ae-b00c-000000000106', 'seed_mira', 4,
     'The batch export worked well. I would like more resize presets.', now() - interval '3 days')
ON CONFLICT (product_id, username) DO NOTHING;

WITH new_carts AS (
    INSERT INTO carts (username)
    VALUES ('seed_anna'), ('seed_mira')
    ON CONFLICT (username) DO NOTHING
    RETURNING id, username
)
INSERT INTO cart_items (cart_id, product_id, quantity, unit_price)
SELECT c.id, p.id, i.quantity, p.price
FROM (VALUES ('seed_anna', 104, 1), ('seed_mira', 103, 2)) AS i(username, product_no, quantity)
JOIN new_carts c USING (username)
JOIN products p ON p.id = ('e96bb6b7-9348-46ae-b00c-000000000' || i.product_no)::uuid;

INSERT INTO wishlists (username, product_id)
VALUES
    ('seed_anna', 'e96bb6b7-9348-46ae-b00c-000000000103'),
    ('seed_anna', 'e96bb6b7-9348-46ae-b00c-000000000108'),
    ('seed_mira', 'e96bb6b7-9348-46ae-b00c-000000000102')
ON CONFLICT (username, product_id) DO NOTHING;

WITH seed_transactions (username, type, amount, comment, age) AS (
    VALUES ('seed_anna', 'deposit', 5000, 'Demo account top-up', 15),
           ('seed_anna', 'withdraw', 700, 'CSV Catalog Cleaner purchase', 8),
           ('seed_mira', 'deposit', 3500, 'Demo account top-up', 12),
           ('seed_mira', 'withdraw', 900, 'Image Optimizer purchase', 4),
           ('seed_bytecraft', 'profit', 630, 'CSV Catalog Cleaner sale', 8),
           ('seed_pixelworks', 'profit', 810, 'Image Optimizer sale', 4),
           ('seed_moderator', 'commission', 70, 'CSV Catalog Cleaner sale', 8),
           ('seed_moderator', 'commission', 90, 'Image Optimizer sale', 4)
), new_balances AS (
    INSERT INTO balances (username, amount)
    SELECT username, sum(CASE WHEN type = 'withdraw' THEN -amount ELSE amount END)
    FROM seed_transactions
    GROUP BY username
    ON CONFLICT (username) DO NOTHING
    RETURNING username
)
INSERT INTO balance_transactions (username, type, amount, comment, created_at)
SELECT t.username, t.type, t.amount, t.comment, now() - t.age * interval '1 day'
FROM seed_transactions t
JOIN new_balances b USING (username);

-- Keep the named demo accounts at the start of each role's numbering.
CREATE TEMP TABLE demo_buyers ON COMMIT DROP AS
SELECT buyer_no,
       CASE buyer_no
           WHEN 1 THEN 'seed_anna'
           WHEN 2 THEN 'seed_mira'
           ELSE 'seed_buyer_' || lpad(buyer_no::text, 3, '0')
       END AS username
FROM generate_series(1, 30) AS numbers(buyer_no);

CREATE TEMP TABLE demo_sellers ON COMMIT DROP AS
SELECT seller_no,
       CASE seller_no
           WHEN 1 THEN 'seed_bytecraft'
           WHEN 2 THEN 'seed_pixelworks'
           ELSE 'seed_seller_' || lpad(seller_no::text, 3, '0')
       END AS username
FROM generate_series(1, 100) AS numbers(seller_no);

CREATE TEMP TABLE demo_admins ON COMMIT DROP AS
SELECT admin_no, username
FROM (VALUES (1, 'seed_moderator'), (2, 'seed_catalog_admin')) AS admins(admin_no, username);

WITH buyer_names (buyer_no, full_name) AS (
    VALUES (3, 'Olivia Martín'), (4, 'Алексей Орлов'), (5, 'Mateo Silva'),
           (6, 'Мария Кузнецова'), (7, 'Priya Shah'), (8, 'Сергей Волков'),
           (9, 'Noah Williams'), (10, 'Ирина Белова'), (11, 'Lina Haddad'),
           (12, 'Артём Миронов'), (13, 'Emma Fischer'), (14, 'Ольга Соколова'),
           (15, 'Jin Park'), (16, 'Илья Морозов'), (17, 'Sofia Costa'),
           (18, 'Вера Лебедева'), (19, 'Amir Khan'), (20, 'Павел Фёдоров'),
           (21, 'Maya Robinson'), (22, 'Елена Попова'), (23, 'Luca Bianchi'),
           (24, 'Денис Егоров'), (25, 'Nora Jensen'), (26, 'Яна Никитина'),
           (27, 'Sam Okafor'), (28, 'Алина Медведева'), (29, 'Zoe Laurent'),
           (30, 'Максим Смирнов')
), seller_names AS (
    SELECT seller_no, username,
           CASE WHEN seller_no <= 50 THEN
               (ARRAY['Avery', 'Blake', 'Cameron', 'Charlie', 'Drew',
                      'Ellis', 'Jamie', 'Robin', 'Rowan', 'Taylor'])[(seller_no - 1) % 10 + 1]
               || ' ' || (ARRAY['Brooks', 'Chen', 'Morgan', 'Rivera', 'Singh'])[(seller_no - 1) / 10 + 1]
           ELSE
               (ARRAY['Олег', 'Антон', 'Дмитрий', 'Никита', 'Роман',
                      'Кирилл', 'Вадим', 'Глеб', 'Игорь', 'Виктор'])[(seller_no - 51) % 10 + 1]
               || ' ' || (ARRAY['Андреев', 'Громов', 'Зайцев', 'Крылов', 'Романов'])[(seller_no - 51) / 10 + 1]
           END AS full_name
    FROM demo_sellers
    WHERE seller_no > 2
), new_accounts AS (
    SELECT b.buyer_no AS account_no, b.username, n.full_name, 'buyer' AS role
    FROM demo_buyers b JOIN buyer_names n USING (buyer_no)
    UNION ALL
    SELECT 100 + seller_no, username, full_name, 'seller' FROM seller_names
    UNION ALL
    SELECT 200 + admin_no, username, 'Catalog Moderator', 'admin' FROM demo_admins WHERE admin_no = 2
)
INSERT INTO users (uid, username, email, password_hash, full_name, role, is_active, created_at)
SELECT ('e96bb6b7-9348-46ae-b10c-' || lpad(account_no::text, 12, '0'))::uuid,
       username, username || '@example.test',
       CASE WHEN role = 'admin' THEN
           '$argon2id$v=19$m=65536,t=3,p=4$umwE7eQdnWgsPQKbatHszg$HGHbt+JykSEb5vPJwNkZCc3rHwb6BUJ37CVuY4NN5Qk'
       ELSE
           '$argon2id$v=19$m=65536,t=3,p=4$gGlCVduXv11oCZdYrTYFZw$WxvBtp8U+1d80i2XvDMd4EsPSi7t0Y+DCxfF8h8jglc'
       END,
       full_name, role, true, now() - (125 + account_no % 80) * interval '1 day'
FROM new_accounts
ON CONFLICT (uid) DO NOTHING;

INSERT INTO sellers (username, display_name, description, created_at)
SELECT u.username,
       CASE WHEN s.seller_no <= 50 THEN u.full_name || ' Studio' ELSE 'Студия ' || u.full_name END,
       CASE WHEN s.seller_no <= 50 THEN
           (ARRAY['Automation scripts for small teams', 'Data processing and reporting tools',
                  'API integrations for internal systems', 'Utilities for publishing workflows'])[(s.seller_no - 1) % 4 + 1]
       ELSE
           (ARRAY['Скрипты автоматизации для небольших команд', 'Инструменты обработки данных и отчётности',
                  'Интеграции API для внутренних систем', 'Утилиты для работы с публикациями'])[(s.seller_no - 1) % 4 + 1]
       END,
       u.created_at
FROM demo_sellers s
JOIN users u USING (username)
WHERE s.seller_no > 2
ON CONFLICT (username) DO NOTHING;

INSERT INTO admins (username, display_name, level_rights, created_at)
SELECT u.username, u.full_name, 2, u.created_at
FROM demo_admins a
JOIN users u USING (username)
WHERE a.admin_no = 2
ON CONFLICT (username) DO NOTHING;

-- Add 9,990 listings to the ten hand-written demo products.
WITH templates (
    template_no, category_slug, title_en, title_ru, description_en, description_ru, base_price, tags
) AS (
    VALUES
        (1, 'api-services', 'Endpoint Health API', 'API проверки доступности',
         'Check HTTP endpoint availability and export response-time history for uptime reports.',
         'Проверяет доступность HTTP-сервисов и выгружает историю времени ответа для отчётов.', 890, 'rest,monitoring'),
        (2, 'api-services', 'Invoice Export API', 'API выгрузки счетов',
         'Export invoice line items as JSON or CSV and reconcile totals by billing period.',
         'Выгружает позиции счетов в JSON или CSV и сверяет суммы за расчётный период.', 1490, 'rest,invoices'),
        (3, 'api-services', 'Webhook Delivery Dashboard', 'Панель доставки вебхуков',
         'Inspect delivery attempts and filter webhook events by destination or response code.',
         'Показывает попытки доставки вебхуков и фильтрует события по получателю и коду ответа.', 1290, 'webhooks,monitoring'),
        (4, 'api-services', 'Catalog Sync API', 'API синхронизации каталога',
         'Synchronize product records by SKU and preview changes before updating a storefront.',
         'Синхронизирует товары по артикулу и показывает изменения перед обновлением витрины.', 1790, 'rest,catalog'),
        (5, 'api-services', 'Currency Format API', 'API форматирования валют',
         'Format amounts for checkout, receipts, and reports using a consistent locale configuration.',
         'Форматирует суммы в корзине, чеках и отчётах по единым региональным настройкам.', 590, 'rest,localization'),
        (6, 'api-services', 'Calendar Availability API', 'API свободных слотов календаря',
         'Merge working hours and calendar events to return available appointment slots.',
         'Учитывает рабочие часы и события календаря при расчёте свободных слотов для записи.', 1190, 'rest,calendar'),
        (7, 'osint', 'Open Dataset Directory', 'Каталог открытых наборов данных',
         'Browse public datasets by publisher, licensing terms, and update frequency.',
         'Подбирает открытые наборы данных по издателю, условиям лицензии и частоте обновления.', 790, 'open-data,research'),
        (8, 'osint', 'Public Record Monitor', 'Монитор открытых реестров',
         'Track changes in published registry exports and compare snapshots by release date.',
         'Отслеживает изменения в выгрузках открытых реестров и сравнивает версии по датам публикации.', 1090, 'open-data,monitoring'),
        (9, 'osint', 'Public Procurement Tracker', 'Трекер государственных закупок',
         'Collect published tender notices and filter them by region, deadline, and topic.',
         'Собирает опубликованные извещения о закупках и фильтрует их по региону, сроку и теме.', 1450, 'open-data,procurement'),
        (10, 'osint', 'Research Source Organizer', 'Менеджер исследовательских источников',
         'Organize references to public reports and record publisher links and collection dates.',
         'Систематизирует ссылки на открытые отчёты и фиксирует адрес источника и дату сбора.', 650, 'research,documentation'),
        (11, 'osint', 'Public Transit Data Explorer', 'Обозреватель данных о транспорте',
         'Explore published transit schedules and compare route coverage by service area.',
         'Помогает изучать открытые расписания и сравнивать покрытие маршрутов по районам.', 890, 'open-data,transport'),
        (12, 'osint', 'Economic Indicator Feed', 'Лента экономических показателей',
         'Collect published statistical releases in a consistent time-series format.',
         'Собирает опубликованные статистические показатели в едином формате временных рядов.', 990, 'open-data,statistics'),
        (13, 'parsers', 'PDF Table Extractor', 'Извлечение таблиц из PDF',
         'Extract tables from text-based PDF statements and export them as editable spreadsheets.',
         'Извлекает таблицы из текстовых PDF-отчётов и сохраняет их в редактируемом формате.', 990, 'pdf,csv'),
        (14, 'parsers', 'RSS Feed Normalizer', 'Нормализация RSS-лент',
         'Convert RSS entries into structured JSON with normalized publication dates and source URLs.',
         'Преобразует записи RSS в структурированный JSON с единым форматом дат и ссылок.', 490, 'rss,json'),
        (15, 'parsers', 'Workbook Importer', 'Импорт данных из Excel',
         'Read selected workbook sheets, standardize column names, and report invalid rows.',
         'Читает выбранные листы Excel, приводит имена столбцов к единому виду и отмечает ошибочные строки.', 690, 'spreadsheet,validation'),
        (16, 'parsers', 'Receipt Data Extractor', 'Извлечение данных из чеков',
         'Convert receipt exports into tables of dates, amounts, taxes, and line items.',
         'Преобразует выгрузки чеков в таблицы с датами, суммами, налогами и позициями.', 1250, 'receipts,csv'),
        (17, 'parsers', 'HTML Catalog Parser', 'Парсер HTML-каталогов',
         'Extract product names, prices, and stock indicators from stored catalog pages.',
         'Извлекает названия, цены и отметки о наличии из сохранённых страниц каталога.', 1090, 'html,catalog'),
        (18, 'parsers', 'Log File Reader', 'Инструмент разбора журналов',
         'Parse application logs into timestamped events grouped by severity and component.',
         'Разбирает журналы приложений на события с отметками времени, уровнем и компонентом.', 790, 'logs,json'),
        (19, 'software', 'Batch Image Converter', 'Пакетный конвертер изображений',
         'Resize image folders and export thumbnails and WebP files using reusable presets.',
         'Меняет размер изображений, создаёт миниатюры и выгружает WebP по сохранённым настройкам.', 750, 'images,webp'),
        (20, 'software', 'Inventory Dashboard', 'Панель учёта остатков',
         'Review stock levels and flag discrepancies before sending an inventory report.',
         'Показывает товарные остатки и отмечает расхождения перед отправкой отчёта.', 2490, 'inventory,dashboard'),
        (21, 'software', 'Audio Clip Organizer', 'Менеджер аудиофрагментов',
         'Tag interview recordings, mark selected sections, and export a searchable clip index.',
         'Позволяет добавлять теги к записям интервью, выделять фрагменты и выгружать указатель.', 1390, 'audio,publishing'),
        (22, 'software', 'Backup Snapshot Browser', 'Обозреватель резервных копий',
         'Browse backup snapshots, compare file versions, and export a restore checklist.',
         'Позволяет просматривать резервные копии, сравнивать версии файлов и выгружать список восстановления.', 1990, 'backup,files'),
        (23, 'software', 'Localization Workspace', 'Редактор переводов интерфейса',
         'Edit translation strings side by side and flag missing keys across locale files.',
         'Показывает строки переводов рядом и отмечает отсутствующие ключи в файлах локализации.', 1490, 'localization,editor'),
        (24, 'software', 'Release Notes Editor', 'Редактор заметок о релизах',
         'Draft release notes from issue lists and export localized Markdown or HTML.',
         'Готовит заметки о релизах по спискам задач и выгружает переводы в Markdown или HTML.', 990, 'markdown,publishing'),
        (25, 'general', 'JSON Schema Review', 'Аудит JSON-схемы',
         'Review a JSON schema and receive annotated validation examples for ambiguous fields.',
         'Проверка JSON-схемы с примерами валидации и комментариями к неоднозначным полям.', 1290, 'json,validation'),
        (26, 'general', 'Storefront Accessibility Review', 'Проверка доступности витрины',
         'Review an online storefront for keyboard navigation, labels, and image descriptions.',
         'Проверка навигации с клавиатуры, подписей к полям и описаний изображений на витрине.', 2290, 'accessibility,catalog'),
        (27, 'general', 'API Documentation Review', 'Проверка документации API',
         'Review the consistency of endpoint descriptions, response examples, and error messages.',
         'Проверка согласованности описаний методов API, примеров ответов и сообщений об ошибках.', 1990, 'rest,documentation'),
        (28, 'general', 'Spreadsheet Workflow Setup', 'Настройка работы с таблицами',
         'Set up an import and reporting workflow around an existing spreadsheet template.',
         'Настройка импорта и отчётности на основе существующего шаблона таблиц.', 1690, 'spreadsheet,reporting'),
        (29, 'general', 'Localization Readiness Review', 'Проверка готовности к локализации',
         'Review an interface for untranslated strings, text expansion, and locale-sensitive formats.',
         'Проверка интерфейса на непереведённые строки, переносы текста и региональные форматы.', 1890, 'localization,review'),
        (30, 'general', 'Data Import Consultation', 'Консультация по импорту данных',
         'Prepare a mapping for legacy fields and a sample checklist for a trial migration.',
         'Подготовка соответствий полей старой системы и списка проверок для пробного импорта.', 2290, 'migration,validation'),
        (31, 'scripts', 'CSV Deduplication Script', 'Скрипт очистки CSV от дублей',
         'Remove duplicate records from CSV exports and generate a report on skipped rows.',
         'Удаляет дубликаты из CSV-выгрузок и формирует отчёт о пропущенных строках.', 450, 'csv,automation'),
        (32, 'scripts', 'Markdown Link Checker', 'Проверка ссылок в Markdown',
         'Scan project documentation for broken links and group findings by source file.',
         'Ищет нерабочие ссылки в документации проекта и группирует результаты по файлам.', 590, 'markdown,documentation'),
        (33, 'scripts', 'Archive Rotation Script', 'Скрипт ротации архивов',
         'Rotate local export archives by retention period and generate an inventory for each run.',
         'Удаляет устаревшие локальные архивы по сроку хранения и формирует список оставшихся файлов.', 650, 'backup,automation'),
        (34, 'scripts', 'Translation Key Exporter', 'Выгрузка ключей переводов',
         'Collect translation keys from project files and export them for review in a spreadsheet.',
         'Собирает ключи переводов из файлов проекта и выгружает их в таблицу для проверки.', 590, 'localization,csv'),
        (35, 'scripts', 'File Batch Renamer', 'Пакетное переименование файлов',
         'Preview and apply naming rules to file batches and write a reversible rename log.',
         'Предварительно показывает новые имена файлов и ведёт журнал для отмены переименования.', 390, 'files,automation'),
        (36, 'scripts', 'Report Scheduler', 'Планировщик отчётов',
         'Schedule recurring exports and organize completed reports by period and topic.',
         'Запускает регулярные выгрузки и раскладывает готовые отчёты по периодам и темам.', 850, 'reporting,automation')
), editions (edition_no, name_en, name_ru, price_multiplier) AS (
    VALUES
        (1, 'Basic', 'Базовый', 1.00),
        (2, 'Standard', 'Стандарт', 1.25),
        (3, 'Pro', 'Профессиональный', 1.55),
        (4, 'Team', 'Командный', 1.90)
), listings AS (
    SELECT product_no,
           1 + (product_no - 1) % 100 AS seller_no,
           1 + ((product_no - 1) / 100 + (product_no - 1) % 100) % 36 AS template_no,
           1 + ((product_no - 1) / 100 + (product_no - 1) / 23) % 4 AS edition_no,
           product_no <= 4990 AS english,
           CASE (product_no + (product_no - 1) / 100) % 20
               WHEN 0 THEN 'draft'
               WHEN 1 THEN 'inactive'
               ELSE 'active'
           END AS status
    FROM generate_series(1, 9990) AS series(product_no)
)
INSERT INTO products (id, seller_id, category_id, title, description, price, tags, status, created_at, updated_at)
SELECT ('e96bb6b7-9348-46ae-b30c-' || lpad(l.product_no::text, 12, '0'))::uuid,
       s.id, c.id,
       CASE WHEN l.english
           THEN format('%s %s %s', t.title_en, e.name_en, lpad(l.product_no::text, 4, '0'))
           ELSE format('%s — тариф «%s» %s', t.title_ru, e.name_ru, lpad(l.product_no::text, 4, '0'))
       END,
       CASE WHEN l.english THEN t.description_en ELSE t.description_ru END,
       round(t.base_price * e.price_multiplier, 2) + (l.product_no * 17) % 200,
       string_to_array(t.tags, ',') || ARRAY[lower(e.name_en), CASE WHEN l.english THEN 'en' ELSE 'ru' END],
       l.status, dates.created_at, dates.created_at
FROM listings l
JOIN templates t USING (template_no)
JOIN editions e USING (edition_no)
JOIN demo_sellers ds USING (seller_no)
JOIN sellers s ON s.username = ds.username
JOIN users u ON u.username = s.username
JOIN categories c ON c.slug = t.category_slug
CROSS JOIN LATERAL (
    SELECT greatest(u.created_at, now() - interval '110 days') AS start_at
) AS listing_window
CROSS JOIN LATERAL (
    SELECT listing_window.start_at + (now() - interval '8 days' - listing_window.start_at)
                                    * ((l.product_no * 421) % 9991 / 9991.0) AS created_at
) AS dates
ON CONFLICT (id) DO NOTHING;

-- Read persisted values so related rows use the current product data on a rerun.
CREATE TEMP TABLE demo_products ON COMMIT DROP AS
SELECT series.product_no, p.id, p.seller_id, p.price, p.status, p.created_at
FROM generate_series(1, 9990) AS series(product_no)
JOIN products p ON p.id = ('e96bb6b7-9348-46ae-b30c-' || lpad(series.product_no::text, 12, '0'))::uuid;

-- Released moderation rows credit the assigned admin on checkout.
WITH new_moderation AS (
    INSERT INTO moderation (admin_id, product_id, status, reason, created_at, updated_at)
    SELECT a.id, p.id, p.status,
           CASE
               WHEN p.status = 'active' THEN ''
               WHEN p.product_no <= 4990 THEN 'Add usage documentation before resubmitting.'
               ELSE 'Добавьте инструкцию по использованию перед повторной отправкой.'
           END,
           p.created_at, p.created_at
    FROM demo_products p
    JOIN demo_admins da ON da.admin_no = 1 + p.product_no % 2
    JOIN admins a ON a.username = da.username
    WHERE p.status IN ('active', 'inactive')
    ON CONFLICT (product_id) DO NOTHING
    RETURNING admin_id
)
UPDATE admins a
SET total_moderation = a.total_moderation + counts.total
FROM (
    SELECT admin_id, count(*)::integer AS total
    FROM new_moderation
    GROUP BY admin_id
) AS counts
WHERE counts.admin_id = a.id;

-- Bulk buyer activity. Run after the demo accounts, catalog, and moderation rows.
CREATE TEMP TABLE demo_checkout_products ON COMMIT DROP AS
SELECT p.id, p.seller_id, s.username AS seller_username, a.username AS admin_username,
       p.price, p.created_at, row_number() OVER (ORDER BY p.product_no) AS slot,
       count(*) OVER () AS product_count
FROM demo_products p
JOIN sellers s ON s.id = p.seller_id
JOIN moderation m ON m.product_id = p.id AND m.status = 'active'
JOIN admins a ON a.id = m.admin_id
WHERE p.status = 'active' AND p.price > 0 AND p.created_at <= now() - interval '3 days';

CREATE TEMP TABLE demo_new_order_items ON COMMIT DROP AS
WITH order_plan AS (
    SELECT b.buyer_no, b.username, o.order_no,
           ('e96bb6b7-9348-46ae-b20c-' || lpad((b.buyer_no * 100 + o.order_no)::text, 12, '0'))::uuid AS order_id,
           CASE
               WHEN o.order_no <= 2 THEN 'delivered'
               WHEN o.order_no = 3 THEN 'paid'
               WHEN o.order_no = n.order_count THEN 'pending'
               WHEN o.order_no % 5 = 0 THEN 'cancelled'
               WHEN o.order_no % 3 = 0 THEN 'paid'
               ELSE 'delivered'
           END AS status,
           greatest(u.created_at, now() - (3 + (n.order_count - o.order_no) * 13 +
                    (b.buyer_no * 23 + o.order_no * 7) % 12) * interval '1 day') AS ordered_at
    FROM demo_buyers b
    JOIN users u ON u.username = b.username
    CROSS JOIN LATERAL (VALUES (7 + b.buyer_no % 6)) AS n(order_count)
    CROSS JOIN LATERAL generate_series(1, n.order_count) AS o(order_no)
    WHERE b.buyer_no > 2
), item_plan AS (
    SELECT o.*, i.item_no, p.id AS product_id, p.price AS unit_price, p.created_at AS published_at,
           1 + (o.buyer_no + o.order_no + i.item_no) % 3 AS quantity
    FROM order_plan o
    CROSS JOIN LATERAL generate_series(1, 1 + (o.buyer_no + o.order_no * 2) % 3) AS i(item_no)
    JOIN demo_checkout_products p ON p.slot = CASE
        WHEN i.item_no = 1 AND o.order_no <= 3
            THEN 1 + (o.buyer_no + o.order_no * 13) % least(48, p.product_count)
        ELSE 49 + (o.buyer_no * 307 + o.order_no * 683 + i.item_no * 1021) % greatest(1, p.product_count - 48)
    END
), priced_orders AS (
    SELECT order_id, username, status, sum(quantity * unit_price) AS total_amount,
           greatest(ordered_at, max(published_at)) AS created_at
    FROM item_plan
    GROUP BY order_id, username, status, ordered_at
), new_orders AS (
    INSERT INTO orders (id, uid, username, status, total_amount, created_at, updated_at)
    SELECT order_id, md5(order_id::text || ':public')::uuid, username, status, total_amount, created_at,
           least(now(), created_at + CASE status
               WHEN 'delivered' THEN interval '1 day'
               WHEN 'cancelled' THEN interval '6 hours'
               WHEN 'paid' THEN interval '10 minutes'
               ELSE interval '0 minutes'
           END)
    FROM priced_orders
    ON CONFLICT (id) DO NOTHING
    RETURNING id, username, status, created_at, updated_at
), new_items AS (
    INSERT INTO order_items (order_id, product_id, quantity, unit_price)
    SELECT i.order_id, i.product_id, i.quantity, i.unit_price
    FROM item_plan i
    JOIN new_orders o ON o.id = i.order_id
    RETURNING order_id, product_id, quantity, total_price
)
SELECT i.order_id, o.username, o.status, o.created_at, o.updated_at,
       i.product_id, i.quantity, i.total_price, plan.buyer_no, plan.order_no, plan.item_no,
       p.seller_id, p.seller_username, p.admin_username
FROM new_items i
JOIN new_orders o ON o.id = i.order_id
JOIN item_plan plan ON plan.order_id = i.order_id AND plan.product_id = i.product_id
JOIN demo_checkout_products p ON p.id = i.product_id;

UPDATE products p
SET sales_count = p.sales_count + sales.quantity
FROM (
    SELECT product_id, sum(quantity) AS quantity
    FROM demo_new_order_items
    WHERE status IN ('paid', 'delivered')
    GROUP BY product_id
) sales
WHERE p.id = sales.product_id;

UPDATE sellers s
SET total_sales = s.total_sales + sales.quantity
FROM (
    SELECT seller_id, sum(quantity) AS quantity
    FROM demo_new_order_items
    WHERE status IN ('paid', 'delivered')
    GROUP BY seller_id
) sales
WHERE s.id = sales.seller_id;

CREATE TEMP TABLE demo_new_review_counts ON COMMIT DROP AS
WITH review_candidates AS (
    SELECT DISTINCT ON (product_id, username) product_id, username, updated_at,
           buyer_no % 2 AS language, (buyer_no + order_no + item_no) % 2 AS variant,
           (buyer_no * 7 + order_no * 17 + item_no * 13) % 12 AS score
    FROM demo_new_order_items
    WHERE status IN ('paid', 'delivered') AND (order_no = 1 OR (buyer_no + order_no + item_no) % 3 = 0)
    ORDER BY product_id, username, updated_at DESC, order_id
), comments (score, rating, comment_en, comment_ru) AS (
    VALUES
        (0, 1, 'The sample worked, but I could not complete my own run.', 'Пример запустился, но на своих данных завершить запуск не удалось.'),
        (1, 2, 'The setup instructions skip an important step.', 'В инструкции по настройке пропущен важный шаг.'),
        (2, 3, 'It does the job. The output was hard to interpret at first.', 'С задачей справляется. Сначала было сложно разобраться в результатах.'),
        (3, 3, 'Useful once configured, although the defaults took some trial and error.', 'После настройки пригодилось, хотя с параметрами по умолчанию пришлось поэкспериментировать.'),
        (4, 4, 'Worked well for a small project. More examples would help.', 'Для небольшого проекта подошло. Хотелось бы больше примеров.'),
        (5, 4, 'The first run was straightforward. I would like clearer error messages.', 'Первый запуск прошёл легко. Сообщения об ошибках могли бы быть понятнее.'),
        (6, 4, 'The results matched the description after a few adjustments.', 'После небольшой настройки результат совпал с описанием.'),
        (7, 4, 'I would use it again. The initial configuration took longer than expected.', 'Воспользуюсь снова. Первичная настройка заняла больше времени, чем ожидалось.'),
        (8, 5, 'The examples were clear and I could use the result immediately.', 'Примеры понятные, результат сразу удалось использовать.'),
        (9, 5, 'Saved time on a recurring task. The supplied instructions were enough.', 'Сэкономило время на регулярной задаче. Инструкции оказалось достаточно.'),
        (10, 5, 'Everything worked with my existing workflow.', 'Всё заработало в моём текущем процессе.'),
        (11, 5, 'I got the expected result on the first attempt.', 'Получилось с первого раза, результат соответствует ожиданиям.')
), new_reviews AS (
    INSERT INTO reviews (product_id, username, rating, comment, created_at)
    SELECT r.product_id, r.username, c.rating,
           CASE r.language WHEN 0 THEN c.comment_en ELSE c.comment_ru END,
           least(now(), r.updated_at + (6 + r.variant * 12) * interval '1 hour')
    FROM review_candidates r
    JOIN comments c USING (score)
    ON CONFLICT (product_id, username) DO NOTHING
    RETURNING product_id
)
SELECT product_id, count(*) AS added_count
FROM new_reviews
GROUP BY product_id;

UPDATE products p
SET rating = scores.rating, reviews_count = p.reviews_count + added.added_count
FROM demo_new_review_counts added
JOIN (
    SELECT r.product_id, avg(r.rating) AS rating
    FROM reviews r
    JOIN demo_new_review_counts added USING (product_id)
    GROUP BY r.product_id
) scores USING (product_id)
WHERE p.id = added.product_id;

UPDATE sellers s
SET rating = scores.rating
FROM (
    SELECT p.seller_id, avg(p.rating) AS rating
    FROM products p
    JOIN (
        SELECT DISTINCT p.seller_id
        FROM demo_new_review_counts added
        JOIN products p ON p.id = added.product_id
    ) reviewed_sellers USING (seller_id)
    GROUP BY p.seller_id
) scores
WHERE s.id = scores.seller_id;

-- Apply money movements only for orders inserted by this run.
CREATE TEMP TABLE demo_new_balance_transactions ON COMMIT DROP AS
WITH settled_items AS (
    SELECT *, round(total_price * 0.10, 2) AS commission
    FROM demo_new_order_items
    WHERE status IN ('paid', 'delivered')
), payments AS (
    SELECT username, order_id, sum(total_price) AS amount, min(created_at) AS created_at
    FROM settled_items
    GROUP BY username, order_id
), movements AS (
    SELECT p.username, 'deposit' AS type, sum(p.amount) + 6000 + b.buyer_no * 100 AS amount,
           'Bulk demo account top-up' AS comment,
           greatest(u.created_at, min(p.created_at) - interval '1 minute') AS created_at
    FROM payments p
    JOIN demo_buyers b USING (username)
    JOIN users u USING (username)
    WHERE NOT EXISTS (
        SELECT 1 FROM balance_transactions t
        WHERE t.username = p.username AND t.type = 'deposit' AND t.comment = 'Bulk demo account top-up'
    )
    GROUP BY p.username, b.buyer_no, u.created_at
    UNION ALL
    SELECT username, 'withdraw', amount, 'Order ' || order_id, created_at FROM payments
    UNION ALL
    SELECT seller_username, 'profit', sum(total_price - commission),
           'Profit from order ' || order_id, min(created_at)
    FROM settled_items
    GROUP BY seller_username, order_id
    UNION ALL
    SELECT admin_username, 'commission', sum(commission),
           'Commission from order ' || order_id, min(created_at)
    FROM settled_items
    GROUP BY admin_username, order_id
)
SELECT * FROM movements WHERE amount > 0;

INSERT INTO balances (username, amount, updated_at)
SELECT username, 0, max(created_at)
FROM demo_new_balance_transactions
GROUP BY username
ON CONFLICT (username) DO NOTHING;

UPDATE balances b
SET amount = b.amount + movements.delta, updated_at = greatest(b.updated_at, movements.last_at)
FROM (
    SELECT username, sum(CASE WHEN type = 'withdraw' THEN -amount ELSE amount END) AS delta,
           max(created_at) AS last_at
    FROM demo_new_balance_transactions
    GROUP BY username
) movements
WHERE b.username = movements.username;

INSERT INTO balance_transactions (username, type, amount, comment, created_at)
SELECT username, type, amount, comment, created_at
FROM demo_new_balance_transactions;

WITH new_carts AS (
    INSERT INTO carts (username, created_at)
    SELECT DISTINCT username, now() - interval '2 hours' FROM demo_new_order_items
    ON CONFLICT (username) DO NOTHING
    RETURNING id, username
)
INSERT INTO cart_items (cart_id, product_id, quantity, unit_price)
SELECT c.id, p.id, 1 + (b.buyer_no + i.item_no) % 2, p.price
FROM new_carts c
JOIN demo_buyers b USING (username)
CROSS JOIN LATERAL generate_series(1, 1 + b.buyer_no % 3) AS i(item_no)
JOIN demo_checkout_products p ON p.slot = 1 + (b.buyer_no * 211 + i.item_no * 433) % p.product_count
ON CONFLICT (cart_id, product_id) DO NOTHING;

INSERT INTO wishlists (username, product_id, created_at)
SELECT b.username, p.id, now() - i.item_no * interval '3 hours'
FROM demo_buyers b
CROSS JOIN LATERAL generate_series(1, 2 + b.buyer_no % 4) AS i(item_no)
JOIN demo_checkout_products p ON p.slot = 1 + (b.buyer_no * 337 + i.item_no * 239) % p.product_count
WHERE EXISTS (SELECT 1 FROM demo_new_order_items i WHERE i.username = b.username)
ON CONFLICT (username, product_id) DO NOTHING;

COMMIT;
