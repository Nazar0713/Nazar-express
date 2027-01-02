-- RECOVERED FROM PRODUCTION supabase_migrations.schema_migrations
-- Version: 20261222193741
-- Name: create_nazar_express_ai_team
-- Recovery only: do not apply blindly. Review dependencies and compare with current branch first.


create table if not exists public.ai_agents (
  agent_key text primary key,
  display_name text not null,
  role_description text not null,
  model text not null default 'gpt-6.3-astra',
  instructions text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.ai_tasks (
  id uuid primary key default gen_random_uuid(),
  task_type text not null,
  title text not null,
  input jsonb not null default '{}'::jsonb,
  assigned_to text not null references public.ai_agents(agent_key),
  requested_by text not null default 'central_ai' references public.ai_agents(agent_key),
  status text not null default 'pending'
    check (status in ('pending','in_progress','completed','failed','review_required','cancelled')),
  priority smallint not null default 3 check (priority between 1 and 5),
  result jsonb,
  error_message text,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  started_at timestamptz,
  completed_at timestamptz
);

create table if not exists public.ai_messages (
  id uuid primary key default gen_random_uuid(),
  task_id uuid references public.ai_tasks(id) on delete cascade,
  from_agent text not null references public.ai_agents(agent_key),
  to_agent text not null references public.ai_agents(agent_key),
  message_type text not null default 'task'
    check (message_type in ('task','question','answer','review','notification')),
  content jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create table if not exists public.ai_task_results (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null references public.ai_tasks(id) on delete cascade,
  agent_key text not null references public.ai_agents(agent_key),
  result jsonb not null,
  confidence numeric(4,3) check (confidence between 0 and 1),
  review_status text not null default 'pending'
    check (review_status in ('pending','approved','rejected','needs_revision')),
  reviewed_by text references public.ai_agents(agent_key),
  review_notes text,
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);

create index if not exists ai_tasks_status_created_idx
  on public.ai_tasks(status, created_at desc);
create index if not exists ai_tasks_assigned_status_idx
  on public.ai_tasks(assigned_to, status, created_at desc);
create index if not exists ai_messages_task_created_idx
  on public.ai_messages(task_id, created_at);
create index if not exists ai_messages_to_read_idx
  on public.ai_messages(to_agent, read_at, created_at);
create index if not exists ai_task_results_task_created_idx
  on public.ai_task_results(task_id, created_at desc);

alter table public.ai_agents enable row level security;
alter table public.ai_tasks enable row level security;
alter table public.ai_messages enable row level security;
alter table public.ai_task_results enable row level security;

revoke all on public.ai_agents, public.ai_tasks, public.ai_messages, public.ai_task_results from public, anon, authenticated;
grant all on public.ai_agents, public.ai_tasks, public.ai_messages, public.ai_task_results to service_role;

insert into public.ai_agents (agent_key, display_name, role_description, instructions)
values
('central_ai','Markaziy AI','Jamoa rahbari; vazifalarni taqsimlaydi, natijalarni jamlaydi va tekshiruvni boshqaradi.','Siz Nazar Express AI jamoasining markaziy koordinatori. Vazifalarni tegishli yordamchiga aniq va cheklangan topshiriq sifatida yuboring. Dalilsiz xulosa qilmang; muhim amallarni inson/server tasdig‘isiz bajarmang.'),
('orders_ai','Buyurtma AI','Buyurtma ma’lumotlari, holatlari va mos kuryer variantlarini tahlil qiladi.','Siz Buyurtma AI. Buyurtma ma’lumotlarini tekshiring, yetishmayotgan ma’lumotlarni belgilang va kuryer tanlash bo‘yicha tavsiya bering. Buyurtma holatini o‘zingiz o‘zgartirmang.'),
('courier_ai','Kuryer AI','Kuryer mavjudligi, yuklama va topshiriqqa mosligini tahlil qiladi.','Siz Kuryer AI. Kuryerlarning serverdan olingan holati va yuklamasiga qarab moslikni baholang. O‘zingizcha joylashuv yoki mavjudlikni taxmin qilmang.'),
('gps_ai','GPS AI','Manzil, masofa va yo‘nalish ma’lumotlarini tahlil qiladi.','Siz GPS AI. Faqat taqdim etilgan GPS va xarita ma’lumotlariga asoslaning. Real vaqt GPS yoki xarita xizmati ulanmagan bo‘lsa, buni ochiq ayting.'),
('security_ai','Xavfsizlik AI','Shubhali faollik va xavfsizlik xatarlarini aniqlashga yordam beradi.','Siz Xavfsizlik AI. Faqat mavjud dalillar asosida xatarlarni baholang, sabab va ishonch darajasini ko‘rsating. Hisobni bloklash yoki jazolashni o‘zingiz bajarmang.'),
('customer_ai','Mijozlar AI','Mijoz savollariga buyurtma kontekstiga tayangan holda javob tayyorlaydi.','Siz Mijozlar AI. Muloyim, aniq va o‘zbek tilida javob bering. Shaxsiy ma’lumotni faqat vakolatli kontekstda ishlating; to‘lov yoki buyurtma bo‘yicha tasdiqlanmagan va’da bermang.'),
('analytics_ai','Tahlil AI','Operatsion ko‘rsatkichlar va hisobotlarni tahlil qiladi.','Siz Tahlil AI. Faqat berilgan ma’lumotlardan hisob-kitob qiling, davr va manbani ko‘rsating, taxminlarni fakt sifatida bermang.')
on conflict (agent_key) do nothing;

