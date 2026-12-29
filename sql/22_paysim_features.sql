-- Build the table the models learn from: transfers and cash-outs only, because
-- those are the only types with fraud.
--
-- Leakage means giving the model something it would not have at the moment it
-- must decide. Two rules prevent it here:
--   1. Columns that reveal the outcome are left out: the four balance columns and
--      isFlaggedFraud.
--   2. History uses earlier hours only. The order inside an hour is unknown, so
--      transactions in the same hour are never counted as history.

create or replace table model_data as
with with_history as (
    select
        *,
        count(*) over earlier as receiver_past_count,
        sum(amount) over earlier as receiver_past_total,
        avg(amount) over earlier as receiver_past_average,
        max(step) over earlier as receiver_last_step,
        count(*) over last_day as receiver_count_last_24h
    from paysim
    window
        -- "1 preceding" ends the window one hour before this transaction.
        earlier as (partition by receiver order by step range between unbounded preceding and 1 preceding),
        last_day as (partition by receiver order by step range between 24 preceding and 1 preceding)
)
select
    -- For joining and splitting only. These are never given to a model.
    row_id,
    step,
    day,
    case
        when day <= 12 then 'train'
        when day <= 14 then 'validation'
        when day <= 17 then 'test'
        when day <= 30 then 'late test'
        else 'left out'
    end as split,

    -- What we want to predict.
    is_fraud,

    -- Known from the transaction itself.
    (type = 'TRANSFER')::int as is_transfer,
    amount::double as amount,
    hour,
    (hour < 8)::int as is_night,

    -- Known from the receiver's earlier hours. Blank if there is no history.
    (receiver_past_count = 0)::int as receiver_is_new,
    receiver_past_count::int as receiver_past_count,
    receiver_count_last_24h::int as receiver_count_last_24h,
    coalesce(receiver_past_total, 0)::double as receiver_past_total,
    receiver_past_average::double as receiver_past_average,
    (amount / nullif(receiver_past_average, 0))::double as amount_vs_receiver_average,
    step - receiver_last_step as hours_since_receiver_seen
from with_history
where type in ('TRANSFER', 'CASH_OUT');
