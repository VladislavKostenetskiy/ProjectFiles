DROP TABLE IF EXISTS shipments_raw;

CREATE TABLE shipments_raw (
    shipment_id        TEXT,
    origin_warehouse   TEXT,
    destination_city   TEXT,
    destination_state  TEXT,
    carrier            TEXT,
    ship_date          TEXT,
    delivery_date      TEXT,
    weight_kg          TEXT,
    freight_cost       TEXT,
    shipment_status    TEXT,
    items_count        TEXT,
    damage_reported    TEXT
);
select * from shipments_raw;

-- 1.Удаляю пробелы в начале и конце предложения.

select 
  shipment_id,
  trim(origin_warehouse) as origin_warehouse,
  trim(destination_city) as destination_city,
  trim(destination_state) as destination_state,
  trim(carrier) as carrier
from shipments_raw;


-- 2.Стандартизация регистра текста
select 
  shipment_id,
  initcap(trim(origin_warehouse)) as origin_warehouse,
  initcap(trim(destination_city)) as destination_city,
  upper(trim(destination_state)) as destination_state,
  initcap(trim(carrier)) as carrier
from shipments_raw;

-- 3.Заменить строку "NULL" и обработать значения c "NULL".

select 
  shipment_id,

  case
    when damage_reported = 'NULL' then null
	else initcap(trim(damage_reported))
  end as damage_reported,

  coalesce(destination_city,'Неизвестно') as destination_city

from shipments_raw;

-- 4. Удаление точно повторяющихся строк (оконные функции)
with ranked as (
select *,
       row_number() over(partition by origin_warehouse,destination_city,carrier,ship_date,weight_kg,
	   freight_cost order by shipment_id) as row_num
from shipments_raw
)
select shipment_id,
    origin_warehouse,
    destination_city,
    destination_state,
    carrier,
    ship_date,
    delivery_date,
    weight_kg,
    freight_cost,
    shipment_status,
    items_count,
    damage_reported
from ranked
where row_num=1;
-- 5. Исправление отрицательных и подозрительных числовых значений

/*В данном случае я решил, что значения отрицательные мы будем считать за ошибку системы,
которая приписала ненужный минус. Поэтому мы просто берем и записываем значение без минуса и оставляем стрелку.
Абсолютно такая же логика и со всеми остальными столбцами таблицы. Я просто их буду менять на значение без минуса.
*/
select shipment_id,
       case
	    when cast(weight_kg as numeric)<0 then abs(cast(weight_kg as numeric))
		when weight_kg::numeric = 0 then null
		else weight_kg::numeric
	   end as weight_kg_cleaned
from shipments_raw;

-- 6. Проверка и исправление логики даты

with parsed as (
    select shipment_id,
           ship_date,
           delivery_date,
           case when pg_input_is_valid(ship_date, 'date')
                then ship_date::date 
				else null
			end as ship_dt,
           case when pg_input_is_valid(delivery_date, 'date')
                then delivery_date::date
				
			end as delivery_dt
    from shipments_raw
)
select shipment_id,
       ship_date,
       delivery_date,
       delivery_dt - ship_dt as transit_days,
       case
           when ship_dt is null or delivery_dt is null then 'INVALID DATE'
           when delivery_dt < ship_dt then 'INVALID'
           when delivery_dt = ship_dt then 'SAME DAY DELIVERY'
           else 'VALID'
       end as data_quality_flag
from parsed;

-- 8 Выбросы 
select shipment_id, freight_cost
from shipments_clean
order by freight_cost desc;
--Нашёл выброс: стоимость 15000 при типичных 200-600. Не удалял, так как нельзя проверить исходные данные(возможно дальняя доставка)

------------------------------------------------------------------------------------------------------------------------------------
------------------------------------------------------------------------------------------------------------------------------------
------------------------------------------------------------------------------------------------------------------------------------
------------------------------------------------------------------------------------------------------------------------------------

-- 7. Объединение всех шагов в одну очищенную таблицу

DROP TABLE IF EXISTS shipments_CLEAN;

CREATE TABLE shipments_CLEAN AS

-- Шаг 1. Удаляю пробелы в начале и конце
WITH step1 AS (
    select
        shipment_id,
        trim(origin_warehouse) as origin_warehouse,
        trim(destination_city) as destination_city,
        trim(destination_state) as destination_state,
        trim(carrier) as carrier,
        trim(ship_date) as ship_date,
        trim(delivery_date) as delivery_date,
        trim(weight_kg) as weight_kg,
        trim(freight_cost) as freight_cost,
        trim(shipment_status) as shipment_status,
        trim(items_count) as items_count,
        trim(damage_reported) as damage_reported
    from shipments_raw
),

-- Шаг 2. Стандартизация регистра текста
step2 AS (
    select
        shipment_id,
        initcap(origin_warehouse) as origin_warehouse,
        initcap(destination_city) as destination_city,
        upper(destination_state) as destination_state,
        initcap(carrier) as carrier,
        ship_date,
        delivery_date,
        weight_kg,
        freight_cost,
        initcap(shipment_status) as shipment_status,
        items_count,
        initcap(damage_reported) as damage_reported
    from step1
),

-- Шаг 3. Заменить строку "NULL" и обработать значения с NULL
step3 AS (
    select
        shipment_id,
        origin_warehouse,
        coalesce(
            case when upper(destination_city) = 'NULL' or destination_city = '' then null
                 else destination_city end,
            'Неизвестно') as destination_city,
        destination_state,
        carrier,
        ship_date,
        delivery_date,
        weight_kg,
        freight_cost,
        shipment_status,
        items_count,
        case
            when upper(damage_reported) = 'NULL' then null
            else damage_reported
        end as damage_reported
    from step2
),

-- Шаг 4. Удаление точно повторяющихся строк (оконные функции)
step4 AS (
    select *,
           row_number() over(partition by origin_warehouse, destination_city, carrier, ship_date, weight_kg,
           freight_cost order by shipment_id) as row_num
    from step3
),

-- Шаг 5. Исправление отрицательных и подозрительных числовых значений
step5 AS (
    select
        shipment_id,
        origin_warehouse,
        destination_city,
        destination_state,
        carrier,
        ship_date,
        delivery_date,
        case
            when not pg_input_is_valid(weight_kg, 'numeric') then null
            when weight_kg::numeric < 0 then abs(weight_kg::numeric)
            when weight_kg::numeric = 0 then null
            else weight_kg::numeric
        end as weight_kg,
        case when pg_input_is_valid(freight_cost, 'numeric') and freight_cost::numeric >= 0
             then abs(freight_cost::numeric) end as freight_cost,
        shipment_status,
        case when pg_input_is_valid(items_count, 'integer')
             then abs(items_count::integer) end as items_count,
        damage_reported
    from step4
    where row_num = 1 and (weight_kg::numeric <> 0 or weight_kg is null)
),

-- Шаг 6. Проверка и исправление логики даты
step6 AS (
    select
        *,
        case when pg_input_is_valid(ship_date, 'date')
             then ship_date::date
        end as ship_dt,
        case when pg_input_is_valid(delivery_date, 'date')
             then delivery_date::date
        end as delivery_dt
    from step5
)

select
    shipment_id,
    origin_warehouse,
    destination_city,
    destination_state,
    carrier,
    ship_dt as ship_date,
    delivery_dt as delivery_date,
    weight_kg,
    freight_cost,
    shipment_status,
    items_count,
    damage_reported,
    delivery_dt - ship_dt as transit_days,
    case
        when ship_dt is null or delivery_dt is null then 'INVALID DATE'
        when delivery_dt < ship_dt then 'INVALID'
        when delivery_dt = ship_dt then 'SAME DAY DELIVERY'
        else 'VALID'
    end as data_quality_flag
from step6;





select * from shipments_clean;














