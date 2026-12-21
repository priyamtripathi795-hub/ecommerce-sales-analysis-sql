se EcomProject
select * from order_clean

select * from customers_cleaned

select * from order_item_cleaned

select * from payment_clean

select * from products_clean

select * from return_clean

---------------------------------------------------------------------------------
select payment_method,count(*) from payment_clean








alter table order_item_cleaned
drop column quantity

alter table order_item_cleaned add  revenue dec

select * from order_item_cleaned

update order_item_cleaned
set revenue = unit_price*quantity_clean
---------------------------
--Q1,Q2,Q3

select sum(revenue) as Total_Revenue,
count( distinct order_id) as count_order,
sum(revenue)/count( distinct order_id) as average_order_value
from order_item_cleaned
----------------------------------
--top 10 product by revenue and cetaegory
select * from order_item_cleaned

select * from products_clean

select top 10 product_name,category,sum(revenue) as revenue,sum(quantity_clean) as unit_sold from order_item_cleaned oi join
products_clean pc on oi.product_id=pc.product_id
group by product_name,category
order by sum(revenue) desc

WITH CTE AS(
select category,sum(revenue) as revenue,sum(quantity_clean) as unit_sold from order_item_cleaned oi join
products_clean pc on oi.product_id=pc.product_id
group by category)

select category,CAST(100*sum(revenue)/sum(sum(revenue)) over() as decimal(5,2)) as per  from CTE
group by category


----------------------------------------
--% share by category
select category, sum(revenue)as revenue,cast(sum(revenue)*100/sum(sum(revenue)) over() as decimal(5,2)) as perce_share_by_revenue from order_item_cleaned oi join
products_clean pc on oi.product_id=pc.product_id
group by category
order by category 

--------------------------------------------

select * from order_clean

select * from customers_cleaned

select * from order_item_cleaned
--revenue by city

select city,sum(revenue)[revenue by city] from order_clean oc join customers_cleaned cc on oc.customer_id=cc.customer_id join order_item_cleaned oi on 
oi.order_id=oc.order_id
group by city

with cte as (
select city,sum(revenue)[revenue_by_city] from order_clean oc join customers_cleaned cc on oc.customer_id=cc.customer_id join order_item_cleaned oi on 
oi.order_id=oc.order_id
group by city)

select city,CAST(100*sum(revenue_by_city)/sum(sum(revenue_by_city)) over() as decimal(5,2))[percent of city revenue]from cte
group by city
order by 



-------------------------------------------

--monthly revenue
select YEAR(order_date_new) yr,
MONTH(order_date_new) mnth,
sum(revenue)
from order_clean oc join order_item_cleaned oi on oc.order_id=oi.order_id
group by MONTH(order_date_new),YEAR(order_date_new)
order by yr,mnth

-------------------------
--return rate

select * from return_clean

select * from order_clean

select count(*)[orders_cosider],
sum(case when order_status='Returned' then 1 else 0 end) as returned_orders,
cast(100*sum(case when order_status = 'Returned' then 1 else 0 end)/count(*) as decimal(5,2)) as return_rate_pct
from order_clean
where order_status in ('Delivered','Shipped','Returned');


--------------------------------------------------
select * from return_clean
---return rate
select return_reason,count(*) as returns,
cast(100*count(*)/sum(count(*)) over() as decimal(5,2)) as share_pct
from return_clean
group by return_reason
order by returns desc
-----------
--money payment split

select payment_method ,count(*),sum(amount) as amount,
cast(100*count(*)/sum(count(*)) over() as decimal(5,2)) as share_pct
from payment_clean
where payment_status='Success'
group by payment_method