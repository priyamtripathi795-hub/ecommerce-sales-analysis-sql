---function problem
select * from products_clean

select * from order_item_cleaned

with cte as(
select category,product_name,sum(revenue) as revenue from order_item_cleaned oi join products_clean pc on oi.product_id=pc.product_id
group by category,product_name),
rankes as(select category,product_name,revenue,DENSE_RANK()over(partition by category order by revenue desc) as rnk
from cte)
select category,product_name,revenue,rnk from rankes
where rnk<=3

-----------------------------------------------------------------------

select * from order_clean

select * from order_item_cleaned

with monthly as(
select YEAR(order_date_new)yr,MONTH(order_date_new)mont,sum(revenue)revenue from order_clean oc join
order_item_cleaned oi on oc.order_id=oi.order_id
where order_date_new is not null
group by YEAR(order_date_new),MONTH(order_date_new))

select yr,mont,revenue,sum(revenue)over(order by yr,mont rows between unbounded preceding and current row) as running_total
from monthly
order by yr,mont

------------------------------------------------------------------------------------------


with monthly as(
select YEAR(order_date_new)yr,MONTH(order_date_new)mont,sum(revenue)revenue from order_clean oc join
order_item_cleaned oi on oc.order_id=oi.order_id
where order_date_new is not null
group by YEAR(order_date_new),MONTH(order_date_new)),

with_prev as(select yr,mont,revenue,lag(revenue)over(order by yr,mont) as prev_revenue
from monthly
)
select yr,mont,revenue,prev_revenue,
cast((revenue-prev_revenue)*100/nullif(prev_revenue,0) as decimal(6,2)) as mom_growth_pct
from with_prev



