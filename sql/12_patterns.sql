-- Turn problems into rates, by cashier, shop, customer and hour.
--
-- A busy cashier has more of everything, so counts mislead. A rate needs a base:
-- the number of chances there were for the problem to happen. For example, the
-- base for "code left blank" is completed M-Pesa sales, and the base for "refund
-- broke the rules" is refunds.

-- One row per chance, for each measure. happened is true if the problem occurred.
create or replace table pattern_items (
    measure varchar not null,
    base varchar not null,
    item varchar not null,
    branch_id varchar not null,
    cashier_id varchar,
    customer_ref varchar,
    hour integer not null,
    value_kes decimal(12, 2) not null,
    happened boolean not null,
    primary key (measure, item)
);

-- Measures based on completed M-Pesa sales. Corrected times are used for hours.
insert into pattern_items
with measures as (
    select * from (values
        ('Code not on the statement', ['Code not on the statement']),
        ('Code already used on another receipt', ['Code already used on another receipt']),
        ('Sale and payment amounts differ', ['Sale amount is more than the payment', 'Sale amount is less than the payment']),
        ('Paid into another shop''s till', ['Paid into another shop''s till']),
        ('M-Pesa code mistyped', ['M-Pesa code mistyped']),
        ('M-Pesa code typed in lowercase', ['M-Pesa code typed in lowercase']),
        ('M-Pesa code left blank', ['M-Pesa code left blank'])
    ) as v(measure, types)
)
select
    m.measure, 'completed M-Pesa sales', s.receipt_no, s.branch_id, s.cashier_id, null,
    hour(t.corrected_time), s.amount,
    exists (select 1 from exceptions e where e.receipt_no = s.receipt_no and list_contains(m.types, e.exception_type))
from measures m
cross join sales s
join sale_times t on t.receipt_no = s.receipt_no
where s.payment_method = 'M-Pesa' and not s.is_voided;

insert into pattern_items
select
    'Refund given', 'completed M-Pesa sales', s.receipt_no, s.branch_id, s.cashier_id, null,
    hour(t.corrected_time), s.amount,
    s.receipt_no in (select receipt_no from refunds)
from sales s
join sale_times t on t.receipt_no = s.receipt_no
where s.payment_method = 'M-Pesa' and not s.is_voided;

insert into pattern_items
select
    'Sale voided', 'all M-Pesa sales', s.receipt_no, s.branch_id, s.cashier_id, null,
    hour(t.corrected_time), s.amount, s.is_voided
from sales s
join sale_times t on t.receipt_no = s.receipt_no
where s.payment_method = 'M-Pesa';

insert into pattern_items
select
    'M-Pesa sale recorded as cash', 'cash sales', s.receipt_no, s.branch_id, s.cashier_id, null,
    hour(t.corrected_time), s.amount,
    s.receipt_no in (select receipt_no from exceptions where exception_type = 'M-Pesa sale recorded as cash')
from sales s
join sale_times t on t.receipt_no = s.receipt_no
where s.payment_method = 'Cash';

-- Measures based on refunds. The customer is the one who received the refund.
insert into pattern_items
select
    'Refund broke the refund rules', 'refunds', r.refund_no, r.branch_id, r.cashier_id, p.customer_ref,
    hour(r.refund_time), r.amount,
    r.refund_no in (select reference from exceptions where exception_type = 'Refund broke the refund rules')
from refunds r
join statement p on p.transaction_code = r.mpesa_code;

-- Measures based on customer payments. The cashier comes from the matched sale, so
-- it is known for reversals only: the other two are payments with no sale of their
-- own. One payment can cover two receipts, so take one cashier.
insert into pattern_items
with measures as (
    select * from (values
        ('Payment reversed after a completed sale'), ('Possible double payment'), ('Payment with no sale recorded')
    ) as v(measure)
),
flagged as (
    select exception_type as measure, transaction_code from exceptions where transaction_code is not null
),
payment_cashier as (
    select m.transaction_code, min(s.cashier_id) as cashier_id
    from matches m join sales s on s.receipt_no = m.receipt_no
    group by m.transaction_code
)
select
    m.measure, 'customer payments', p.transaction_code, p.branch_id,
    if(m.measure = 'Payment reversed after a completed sale', c.cashier_id, null), p.customer_ref,
    hour(p.completed_at), p.paid_in,
    exists (select 1 from flagged f where f.measure = m.measure and f.transaction_code = p.transaction_code)
from measures m
cross join statement p
left join payment_cashier c on c.transaction_code = p.transaction_code
where p.transaction_type = 'Customer payment';


-- COUNT EACH GROUP ------------------------------------------------------------
-- compared_with is who the group is measured against. A cashier is measured
-- twice: against everyone, and against colleagues in the same shop. If a whole
-- shop has a problem, the second comparison stops us blaming one person for it.
-- Hours are also measured twice, because one shop can have a problem at one time.
create or replace table pattern_groups as
with grouped as (
    select measure, base, 'cashier' as dimension, cashier_id as group_name, 'all other cashiers' as compared_with,
        count(*) as chances, count(*) filter (happened) as items, sum(value_kes) filter (happened) as value_kes, 'all' as pool
    from pattern_items where cashier_id is not null group by all
    union all
    -- The cashier's own shop, because a payment can land in another shop's till.
    select measure, base, 'cashier', cashier_id, 'colleagues in the same shop',
        count(*), count(*) filter (happened), sum(value_kes) filter (happened), c.branch_id
    from pattern_items p join cashiers c using (cashier_id) group by all
    union all
    select measure, base, 'shop', branch_id, 'all other shops',
        count(*), count(*) filter (happened), sum(value_kes) filter (happened), 'all'
    from pattern_items group by all
    union all
    select measure, base, 'customer', customer_ref, 'all other customers',
        count(*), count(*) filter (happened), sum(value_kes) filter (happened), 'all'
    from pattern_items where customer_ref is not null group by all
    union all
    select measure, base, 'hour', lpad(hour::varchar, 2, '0') || ':00', 'all other hours',
        count(*), count(*) filter (happened), sum(value_kes) filter (happened), 'all'
    from pattern_items group by all
    union all
    select measure, base, 'hour', branch_id || ' ' || lpad(hour::varchar, 2, '0') || ':00', 'other hours in the same shop',
        count(*), count(*) filter (happened), sum(value_kes) filter (happened), branch_id
    from pattern_items group by all
)
select
    * exclude (pool, value_kes),
    coalesce(value_kes, 0) as value_kes,
    sum(chances) over same_pool as pool_chances,
    sum(items) over same_pool as pool_items
from grouped
window same_pool as (partition by measure, dimension, compared_with, pool);
