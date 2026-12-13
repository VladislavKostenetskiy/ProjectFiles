# Часть 1: анализ данных интернет-магазина с помощью SQL и построение дашбордов.

## Цель
Ответить на бизнес-вопросы о продажах, клиентах, доставке и товарах с помощью SQL.

## Данные
9 таблиц Olist, база PostgreSQL. Источник: [Датасет Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce?resource=download).

<img width="738" height="722" alt="Схема связей таблиц" src="https://github.com/user-attachments/assets/6d1356cf-e3ce-46e9-a2be-53656c030ec8" />


---

## A. Продажи

### 1. Как менялась выручка по месяцам?

```sql
select
      date_trunc('month',o.order_purchase_timestamp)::date as month,
	  sum(i.price) as revenue
from orders_clean o
join order_items_clean i using(order_id)
where o.order_status='delivered'
group by month
order by month;
```

**Результат:**

| month      | revenue   |
|------------|-----------|
| 2017-01-01 | 138488.04 |
| 2017-02-01 | 291908.01 |

**Вывод:** здесь одно-два предложения о том, что видно в цифрах.

---

### 2. Следующий вопрос...
