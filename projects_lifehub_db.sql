--
-- PostgreSQL database cluster dump
--

\restrict ces4y6uUEEZjldOo7oNSEJfwR9qitlYYuJVttB85VJkDKR9F2GD5QVQnwVmltbp

SET default_transaction_read_only = off;

SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;

--
-- Roles
--

CREATE ROLE lifehub;
ALTER ROLE lifehub WITH SUPERUSER INHERIT CREATEROLE CREATEDB LOGIN REPLICATION BYPASSRLS PASSWORD 'SCRAM-SHA-256$4096:XRa+pdMymXGW1OQ0f2aeQA==$/uK/BeEcuaTqm8RNid+RAde/fpaQ28wVkNPIAj0mnmw=:CPAyWUCSj7Knkb2pfcSIu9lENzER/GK7HoRQK0gqvE0=';

--
-- User Configurations
--








\unrestrict ces4y6uUEEZjldOo7oNSEJfwR9qitlYYuJVttB85VJkDKR9F2GD5QVQnwVmltbp

--
-- Databases
--

--
-- Database "template1" dump
--

\connect template1

--
-- PostgreSQL database dump
--

\restrict kLNfXCIvCaEOBhc41Jn4ex5KDbfwbt0wx4FwkMvI8TggXveGzgapZCLAzhfRVDx

-- Dumped from database version 16.13
-- Dumped by pg_dump version 16.13

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- PostgreSQL database dump complete
--

\unrestrict kLNfXCIvCaEOBhc41Jn4ex5KDbfwbt0wx4FwkMvI8TggXveGzgapZCLAzhfRVDx

--
-- Database "lifehub_production" dump
--

--
-- PostgreSQL database dump
--

\restrict eS0wjCiXmU29HwSTq3Ki6Wt8TOnQ5EEZ4NJI4mJ2Swvuccao7Nfl84hfU172nrt

-- Dumped from database version 16.13
-- Dumped by pg_dump version 16.13

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: lifehub_production; Type: DATABASE; Schema: -; Owner: lifehub
--

CREATE DATABASE lifehub_production WITH TEMPLATE = template0 ENCODING = 'UTF8' LOCALE_PROVIDER = libc LOCALE = 'en_US.utf8';


ALTER DATABASE lifehub_production OWNER TO lifehub;

\unrestrict eS0wjCiXmU29HwSTq3Ki6Wt8TOnQ5EEZ4NJI4mJ2Swvuccao7Nfl84hfU172nrt
\connect lifehub_production
\restrict eS0wjCiXmU29HwSTq3Ki6Wt8TOnQ5EEZ4NJI4mJ2Swvuccao7Nfl84hfU172nrt

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: active_storage_attachments; Type: TABLE; Schema: public; Owner: lifehub
--

CREATE TABLE public.active_storage_attachments (
    id bigint NOT NULL,
    name character varying NOT NULL,
    record_type character varying NOT NULL,
    record_id bigint NOT NULL,
    blob_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


ALTER TABLE public.active_storage_attachments OWNER TO lifehub;

--
-- Name: active_storage_attachments_id_seq; Type: SEQUENCE; Schema: public; Owner: lifehub
--

CREATE SEQUENCE public.active_storage_attachments_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.active_storage_attachments_id_seq OWNER TO lifehub;

--
-- Name: active_storage_attachments_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: lifehub
--

ALTER SEQUENCE public.active_storage_attachments_id_seq OWNED BY public.active_storage_attachments.id;


--
-- Name: active_storage_blobs; Type: TABLE; Schema: public; Owner: lifehub
--

CREATE TABLE public.active_storage_blobs (
    id bigint NOT NULL,
    key character varying NOT NULL,
    filename character varying NOT NULL,
    content_type character varying,
    metadata text,
    service_name character varying NOT NULL,
    byte_size bigint NOT NULL,
    checksum character varying,
    created_at timestamp(6) without time zone NOT NULL
);


ALTER TABLE public.active_storage_blobs OWNER TO lifehub;

--
-- Name: active_storage_blobs_id_seq; Type: SEQUENCE; Schema: public; Owner: lifehub
--

CREATE SEQUENCE public.active_storage_blobs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.active_storage_blobs_id_seq OWNER TO lifehub;

--
-- Name: active_storage_blobs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: lifehub
--

ALTER SEQUENCE public.active_storage_blobs_id_seq OWNED BY public.active_storage_blobs.id;


--
-- Name: active_storage_variant_records; Type: TABLE; Schema: public; Owner: lifehub
--

CREATE TABLE public.active_storage_variant_records (
    id bigint NOT NULL,
    blob_id bigint NOT NULL,
    variation_digest character varying NOT NULL
);


ALTER TABLE public.active_storage_variant_records OWNER TO lifehub;

--
-- Name: active_storage_variant_records_id_seq; Type: SEQUENCE; Schema: public; Owner: lifehub
--

CREATE SEQUENCE public.active_storage_variant_records_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.active_storage_variant_records_id_seq OWNER TO lifehub;

--
-- Name: active_storage_variant_records_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: lifehub
--

ALTER SEQUENCE public.active_storage_variant_records_id_seq OWNED BY public.active_storage_variant_records.id;


--
-- Name: ar_internal_metadata; Type: TABLE; Schema: public; Owner: lifehub
--

CREATE TABLE public.ar_internal_metadata (
    key character varying NOT NULL,
    value character varying,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


ALTER TABLE public.ar_internal_metadata OWNER TO lifehub;

--
-- Name: asset_items; Type: TABLE; Schema: public; Owner: lifehub
--

CREATE TABLE public.asset_items (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    name character varying NOT NULL,
    description text DEFAULT ''::text NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


ALTER TABLE public.asset_items OWNER TO lifehub;

--
-- Name: asset_items_id_seq; Type: SEQUENCE; Schema: public; Owner: lifehub
--

CREATE SEQUENCE public.asset_items_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.asset_items_id_seq OWNER TO lifehub;

--
-- Name: asset_items_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: lifehub
--

ALTER SEQUENCE public.asset_items_id_seq OWNED BY public.asset_items.id;


--
-- Name: asset_snapshots; Type: TABLE; Schema: public; Owner: lifehub
--

CREATE TABLE public.asset_snapshots (
    id bigint NOT NULL,
    asset_item_id bigint NOT NULL,
    amount numeric(14,2) NOT NULL,
    recorded_on date NOT NULL,
    note text,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


ALTER TABLE public.asset_snapshots OWNER TO lifehub;

--
-- Name: asset_snapshots_id_seq; Type: SEQUENCE; Schema: public; Owner: lifehub
--

CREATE SEQUENCE public.asset_snapshots_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.asset_snapshots_id_seq OWNER TO lifehub;

--
-- Name: asset_snapshots_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: lifehub
--

ALTER SEQUENCE public.asset_snapshots_id_seq OWNED BY public.asset_snapshots.id;


--
-- Name: memos; Type: TABLE; Schema: public; Owner: lifehub
--

CREATE TABLE public.memos (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    title character varying NOT NULL,
    content text DEFAULT ''::text NOT NULL,
    tags character varying[] DEFAULT '{}'::character varying[],
    pinned boolean DEFAULT false NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    memo_type character varying DEFAULT 'normal'::character varying NOT NULL,
    deadline_at timestamp(6) without time zone
);


ALTER TABLE public.memos OWNER TO lifehub;

--
-- Name: memos_id_seq; Type: SEQUENCE; Schema: public; Owner: lifehub
--

CREATE SEQUENCE public.memos_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.memos_id_seq OWNER TO lifehub;

--
-- Name: memos_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: lifehub
--

ALTER SEQUENCE public.memos_id_seq OWNED BY public.memos.id;


--
-- Name: schema_migrations; Type: TABLE; Schema: public; Owner: lifehub
--

CREATE TABLE public.schema_migrations (
    version character varying NOT NULL
);


ALTER TABLE public.schema_migrations OWNER TO lifehub;

--
-- Name: transactions; Type: TABLE; Schema: public; Owner: lifehub
--

CREATE TABLE public.transactions (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    title character varying NOT NULL,
    amount numeric(12,2) NOT NULL,
    transaction_type character varying NOT NULL,
    category character varying NOT NULL,
    date date NOT NULL,
    note text,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


ALTER TABLE public.transactions OWNER TO lifehub;

--
-- Name: transactions_id_seq; Type: SEQUENCE; Schema: public; Owner: lifehub
--

CREATE SEQUENCE public.transactions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.transactions_id_seq OWNER TO lifehub;

--
-- Name: transactions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: lifehub
--

ALTER SEQUENCE public.transactions_id_seq OWNED BY public.transactions.id;


--
-- Name: user_files; Type: TABLE; Schema: public; Owner: lifehub
--

CREATE TABLE public.user_files (
    id bigint NOT NULL,
    user_id bigint NOT NULL,
    folder character varying DEFAULT '/'::character varying,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


ALTER TABLE public.user_files OWNER TO lifehub;

--
-- Name: user_files_id_seq; Type: SEQUENCE; Schema: public; Owner: lifehub
--

CREATE SEQUENCE public.user_files_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.user_files_id_seq OWNER TO lifehub;

--
-- Name: user_files_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: lifehub
--

ALTER SEQUENCE public.user_files_id_seq OWNED BY public.user_files.id;


--
-- Name: users; Type: TABLE; Schema: public; Owner: lifehub
--

CREATE TABLE public.users (
    id bigint NOT NULL,
    name character varying DEFAULT ''::character varying NOT NULL,
    email character varying DEFAULT ''::character varying NOT NULL,
    encrypted_password character varying DEFAULT ''::character varying NOT NULL,
    reset_password_token character varying,
    reset_password_sent_at timestamp(6) without time zone,
    remember_created_at timestamp(6) without time zone,
    jti character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


ALTER TABLE public.users OWNER TO lifehub;

--
-- Name: users_id_seq; Type: SEQUENCE; Schema: public; Owner: lifehub
--

CREATE SEQUENCE public.users_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.users_id_seq OWNER TO lifehub;

--
-- Name: users_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: lifehub
--

ALTER SEQUENCE public.users_id_seq OWNED BY public.users.id;


--
-- Name: active_storage_attachments id; Type: DEFAULT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.active_storage_attachments ALTER COLUMN id SET DEFAULT nextval('public.active_storage_attachments_id_seq'::regclass);


--
-- Name: active_storage_blobs id; Type: DEFAULT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.active_storage_blobs ALTER COLUMN id SET DEFAULT nextval('public.active_storage_blobs_id_seq'::regclass);


--
-- Name: active_storage_variant_records id; Type: DEFAULT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.active_storage_variant_records ALTER COLUMN id SET DEFAULT nextval('public.active_storage_variant_records_id_seq'::regclass);


--
-- Name: asset_items id; Type: DEFAULT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.asset_items ALTER COLUMN id SET DEFAULT nextval('public.asset_items_id_seq'::regclass);


--
-- Name: asset_snapshots id; Type: DEFAULT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.asset_snapshots ALTER COLUMN id SET DEFAULT nextval('public.asset_snapshots_id_seq'::regclass);


--
-- Name: memos id; Type: DEFAULT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.memos ALTER COLUMN id SET DEFAULT nextval('public.memos_id_seq'::regclass);


--
-- Name: transactions id; Type: DEFAULT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.transactions ALTER COLUMN id SET DEFAULT nextval('public.transactions_id_seq'::regclass);


--
-- Name: user_files id; Type: DEFAULT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.user_files ALTER COLUMN id SET DEFAULT nextval('public.user_files_id_seq'::regclass);


--
-- Name: users id; Type: DEFAULT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.users ALTER COLUMN id SET DEFAULT nextval('public.users_id_seq'::regclass);


--
-- Data for Name: active_storage_attachments; Type: TABLE DATA; Schema: public; Owner: lifehub
--

COPY public.active_storage_attachments (id, name, record_type, record_id, blob_id, created_at) FROM stdin;
1	file	UserFile	1	1	2026-04-07 07:34:52.180004
2	file	UserFile	2	2	2026-04-07 07:34:52.5903
3	file	UserFile	3	3	2026-04-07 07:34:52.88958
4	file	UserFile	4	4	2026-04-07 07:34:52.89077
5	file	UserFile	5	5	2026-04-07 07:34:53.076674
6	file	UserFile	6	6	2026-04-07 07:34:53.099899
7	file	UserFile	7	7	2026-04-07 07:34:53.139933
8	file	UserFile	8	8	2026-04-07 07:34:53.184526
9	file	UserFile	9	9	2026-04-07 07:34:53.246265
10	file	UserFile	10	10	2026-04-07 07:34:53.304648
11	file	UserFile	11	11	2026-04-07 07:34:54.188287
\.


--
-- Data for Name: active_storage_blobs; Type: TABLE DATA; Schema: public; Owner: lifehub
--

COPY public.active_storage_blobs (id, key, filename, content_type, metadata, service_name, byte_size, checksum, created_at) FROM stdin;
1	pvwx79sl2h945d27mwnimrzs7jp1	이력서(ver.2026).docx	application/vnd.openxmlformats-officedocument.wordprocessingml.document	{"identified":true,"analyzed":true}	amazon	21753	qD9VPgltVnt50ARS3WX65w==	2026-04-07 07:34:52.171481
2	h4hykvgm7a5tp80fzyyiqvpqazy7	사증신청서.pdf	application/pdf	{"identified":true,"analyzed":true}	amazon	304956	urMoX78CjbT5RxeahRVtrg==	2026-04-07 07:34:52.587898
3	yrsmd4qkvn9w82632f5nm1ekj6r6	사증신청서_샘플.pdf	application/pdf	{"identified":true,"analyzed":true}	amazon	468390	zBjfllK8eLJdeX2QfIB4OA==	2026-04-07 07:34:52.886435
4	niia3e2ve8ge8dqoasbjfatkq0zh	이력서+샘플 (1).pdf	application/pdf	{"identified":true,"analyzed":true}	amazon	93927	SPruvqU/iQQ3tcPIp6SBBw==	2026-04-07 07:34:52.888301
5	knkjmzxi659m6wcoziml61pqafu7	스마트민방위교육.pdf	application/pdf	{"identified":true,"analyzed":true}	amazon	454747	wEpWrpgae0mSjoB+QQasOg==	2026-04-07 07:34:53.072623
6	00zmumlvsirgqatjpcbgd3rsylp2	워홀서류양식_2024.zip	application/zip	{"identified":true,"analyzed":true}	amazon	772117	t6ckWpxHIIg9RTncBoPbLg==	2026-04-07 07:34:53.097149
7	xcl7pug5lbhuvvrygma6qmo3ijou	이력서+샘플.pdf	application/pdf	{"identified":true,"analyzed":true}	amazon	93927	SPruvqU/iQQ3tcPIp6SBBw==	2026-04-07 07:34:53.135318
8	3388lar2o5s63zma3btp4shjcu6s	재직증명서 김숙현.pdf	application/pdf	{"identified":true,"analyzed":true}	amazon	213031	wuxupbXd/V0xTi6zF0jRZA==	2026-04-07 07:34:53.17668
9	lfilff44pmnnkrhv411045n6cou3	조사표(ver.2026).pdf	application/pdf	{"identified":true,"analyzed":true}	amazon	128072	XYHSwbOSRx4AwXs+eJsiww==	2026-04-07 07:34:53.245321
10	hk0uzocg2up9yeoz6dmkqnw4yjcr	체크리스트.pdf	application/pdf	{"identified":true,"analyzed":true}	amazon	61222	AcE2movEU9zh2qmAMyWhLA==	2026-04-07 07:34:53.303526
11	28jvnhg36iqocn4y43v4hj9q2u2r	소득증명서.pdf	application/pdf	{"identified":true,"analyzed":true}	amazon	1579534	19ynBZiEk2Ixh26TVVHFEQ==	2026-04-07 07:34:54.187314
\.


--
-- Data for Name: active_storage_variant_records; Type: TABLE DATA; Schema: public; Owner: lifehub
--

COPY public.active_storage_variant_records (id, blob_id, variation_digest) FROM stdin;
\.


--
-- Data for Name: ar_internal_metadata; Type: TABLE DATA; Schema: public; Owner: lifehub
--

COPY public.ar_internal_metadata (key, value, created_at, updated_at) FROM stdin;
environment	production	2026-04-05 09:19:28.992123	2026-04-05 09:19:28.992125
\.


--
-- Data for Name: asset_items; Type: TABLE DATA; Schema: public; Owner: lifehub
--

COPY public.asset_items (id, user_id, name, description, created_at, updated_at) FROM stdin;
1	1	d		2026-04-05 12:13:32.702882	2026-04-05 12:13:32.702882
3	2	現金		2026-04-05 12:46:14.630944	2026-04-05 12:46:14.630944
5	2	メイプルストーリー		2026-04-06 05:11:13.908564	2026-04-06 05:11:13.908564
7	2	スマホ		2026-05-03 12:33:35.72496	2026-05-03 12:33:35.72496
4	2	パソコン		2026-04-05 13:56:22.413702	2026-05-03 12:33:52.665065
9	2	paypay		2026-06-10 17:36:35.73244	2026-06-10 17:36:35.73244
\.


--
-- Data for Name: asset_snapshots; Type: TABLE DATA; Schema: public; Owner: lifehub
--

COPY public.asset_snapshots (id, asset_item_id, amount, recorded_on, note, created_at, updated_at) FROM stdin;
1	1	11.00	2026-04-05	\N	2026-04-05 12:13:36.477382	2026-04-05 12:13:36.477382
4	3	0.00	2022-11-05	コイン	2026-04-05 12:47:58.994887	2026-04-05 12:49:37.38108
3	3	864000.00	2022-04-29	会社	2026-04-05 12:46:33.8407	2026-04-05 12:49:48.24713
5	3	280000.00	2025-09-09	ちょきん？	2026-04-05 12:55:21.724445	2026-04-05 12:55:36.67528
6	3	81000.00	2025-09-10	株	2026-04-05 12:56:02.555526	2026-04-05 12:56:02.555526
7	3	130000.00	2025-12-01	お小遣い	2026-04-05 13:14:05.156801	2026-04-05 13:14:05.156801
8	3	20000.00	2025-12-10	遊び	2026-04-05 13:16:22.360055	2026-04-05 13:16:22.360055
9	3	73000.00	2025-12-11	macbook販売	2026-04-05 13:16:49.950039	2026-04-05 13:16:49.950039
10	3	0.00	2025-12-17	遊び	2026-04-05 13:17:10.662125	2026-04-05 13:17:10.662125
11	3	350000.00	2025-12-18	入学金	2026-04-05 13:17:35.919396	2026-04-05 13:17:35.919396
12	3	410000.00	2025-12-23	お小遣い	2026-04-05 13:18:36.864164	2026-04-05 13:18:36.864164
61	3	240000.00	2026-07-01	仕送り	2026-06-18 05:46:22.837347	2026-06-18 05:46:22.837347
14	3	150000.00	2026-02-11	日本から帰ってきた時	2026-04-05 13:21:11.650455	2026-04-05 13:21:11.650455
16	3	100000.00	2026-02-20	食費	2026-04-05 13:22:29.837143	2026-04-05 13:22:29.837143
18	3	380000.00	2026-01-23	学費	2026-04-05 13:26:04.45328	2026-04-05 13:26:04.45328
20	3	170000.00	2026-02-07	あの日	2026-04-05 13:29:52.806757	2026-04-05 13:29:52.806757
21	3	243000.00	2026-02-24	貯金してたドル割り＋お小遣い	2026-04-05 13:36:24.553546	2026-04-05 13:36:24.553546
22	3	319000.00	2026-02-28	お小遣い	2026-04-05 13:36:42.033318	2026-04-05 13:36:42.033318
23	3	280000.00	2026-03-04	メイプルストリー	2026-04-05 13:40:57.893154	2026-04-05 13:40:57.893154
13	3	150000.00	2025-12-26	飛田	2026-04-05 13:19:08.812095	2026-04-05 13:43:22.921731
19	3	230000.00	2026-01-31	飛田＋仁川部屋	2026-04-05 13:27:28.647326	2026-04-05 13:43:29.692686
15	3	110000.00	2026-02-14	部屋の追加契約＋デスクトップ	2026-04-05 13:21:49.916054	2026-04-05 13:43:59.760263
25	3	35000.00	2026-03-23	オークハウス契約	2026-04-05 13:48:35.873792	2026-04-05 13:48:35.873792
26	3	115000.00	2026-03-24	お小遣い	2026-04-05 13:49:13.553456	2026-04-05 13:49:13.553456
27	3	170000.00	2026-03-27	飛行機＋教科書	2026-04-05 13:50:12.279609	2026-04-05 13:50:12.279609
24	3	180000.00	2026-03-21	16g MacBook購入＋デスクトップ販売 - 出前	2026-04-05 13:45:15.809144	2026-04-05 13:52:23.122882
28	3	235000.00	2026-03-31	お小遣い	2026-04-05 13:53:44.120687	2026-04-05 13:53:44.120687
29	3	280000.00	2026-04-02	macbook販売 - 生活費	2026-04-05 13:54:31.502077	2026-04-05 13:54:31.502077
30	3	300000.00	2026-04-04	mapleマニー	2026-04-05 13:55:24.144353	2026-04-05 13:55:24.144353
31	3	330000.00	2026-04-08	+ 保証金 - ktx	2026-04-05 14:00:59.425019	2026-04-05 14:00:59.425019
17	3	90000.00	2026-01-04	- m1mac購入	2026-04-05 13:24:48.911421	2026-04-05 14:08:49.803781
35	4	55000.00	2026-01-04	+m1mac	2026-04-05 14:09:25.473482	2026-04-05 14:09:25.473482
37	4	160000.00	2026-03-21	m2.16g.15インチ	2026-04-05 14:11:28.772835	2026-04-05 14:12:37.244246
38	4	105000.00	2026-04-02	m1販売	2026-04-05 14:13:10.342801	2026-04-05 14:13:10.342801
42	3	0.00	2021-10-01	\N	2026-04-08 07:39:47.250834	2026-04-08 07:40:31.733394
43	3	380000.00	2026-04-12	+受任料+ちゃんとした円レート化	2026-04-12 13:51:04.251495	2026-04-12 13:51:04.251495
44	3	385000.00	2026-04-14	+服代-ワーホリ手数料-クレジット完全返済	2026-04-14 05:57:29.423988	2026-04-14 05:57:29.423988
45	3	405000.00	2026-04-21	+メイプル(労働収入)	2026-05-03 11:57:18.779422	2026-05-03 11:57:18.779422
46	3	450000.00	2026-04-23	+家賃 - 日本での生活費	2026-05-03 11:58:15.211357	2026-05-03 11:58:15.211357
47	3	540000.00	2026-04-30	+仕送り	2026-05-03 12:01:46.750432	2026-05-03 12:03:59.204451
48	3	580000.00	2026-05-01	+株	2026-05-03 12:04:18.694249	2026-05-03 12:04:18.694249
50	7	50000.00	2025-05-01	xs, 14plus	2026-05-03 12:34:58.412887	2026-05-03 12:34:58.412887
54	3	380000.00	2026-05-21	\N	2026-05-21 00:42:59.908423	2026-05-21 00:43:19.763787
41	5	25000.00	2026-03-04	\N	2026-04-06 05:11:45.683746	2026-05-24 02:47:26.283518
56	3	430000.00	2026-06-01	お小遣い	2026-05-24 02:49:14.446587	2026-05-24 02:49:14.446587
55	3	360000.00	2026-05-24	\N	2026-05-24 02:48:35.814293	2026-05-24 02:49:29.646406
57	9	60000.00	2026-06-11	\N	2026-06-10 17:37:03.500612	2026-06-10 17:37:03.500612
58	3	400000.00	2026-06-11	韓国旅行後	2026-06-10 17:39:41.496584	2026-06-10 18:05:48.197331
59	3	90000.00	2026-06-24	-初期費用-家賃(7月)	2026-06-18 05:42:14.17509	2026-06-18 05:42:14.17509
60	9	0.00	2026-06-24	最初の家具	2026-06-18 05:45:20.634736	2026-06-18 05:45:20.634736
\.


--
-- Data for Name: memos; Type: TABLE DATA; Schema: public; Owner: lifehub
--

COPY public.memos (id, user_id, title, content, tags, pinned, created_at, updated_at, memo_type, deadline_at) FROM stdin;
1	1	dd	dd	{}	f	2026-04-05 12:13:21.66168	2026-04-05 12:13:21.66168	normal	\N
5	2	jonginblog　修正	基本ブログのようにまずCRUD実装\n\n見た目改善大幅にする	{}	f	2026-04-06 06:00:05.140909	2026-04-06 06:00:05.140909	normal	\N
6	2	オークション　修正	まずログインバグ直す\n\nバロテム、ゲームボスのようなUI\n	{}	f	2026-04-06 06:00:58.442396	2026-04-06 06:00:58.442396	normal	\N
7	2	lifehub管理者　修正		{}	f	2026-04-06 06:01:09.911997	2026-04-06 06:01:09.911997	normal	\N
2	2	lifehub 修正	ログインエラーなどエラー内容が英語で表示されているので全てのエラー表記は日本語にすること	{}	t	2026-04-05 14:51:18.212764	2026-04-06 12:49:17.122124	normal	\N
\.


--
-- Data for Name: schema_migrations; Type: TABLE DATA; Schema: public; Owner: lifehub
--

COPY public.schema_migrations (version) FROM stdin;
20240101000001
20240101000002
20240101000003
20240101000004
20240101000005
20260401120000
20260403191705
\.


--
-- Data for Name: transactions; Type: TABLE DATA; Schema: public; Owner: lifehub
--

COPY public.transactions (id, user_id, title, amount, transaction_type, category, date, note, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: user_files; Type: TABLE DATA; Schema: public; Owner: lifehub
--

COPY public.user_files (id, user_id, folder, created_at, updated_at) FROM stdin;
1	2	/	2026-04-07 07:34:52.141394	2026-04-07 07:34:52.442909
2	2	/	2026-04-07 07:34:52.578449	2026-04-07 07:34:52.657733
3	2	/	2026-04-07 07:34:52.878829	2026-04-07 07:34:52.983098
4	2	/	2026-04-07 07:34:52.880741	2026-04-07 07:34:53.038471
5	2	/	2026-04-07 07:34:53.043471	2026-04-07 07:34:53.190683
6	2	/	2026-04-07 07:34:53.061491	2026-04-07 07:34:53.230142
7	2	/	2026-04-07 07:34:53.117722	2026-04-07 07:34:53.261021
8	2	/	2026-04-07 07:34:53.15406	2026-04-07 07:34:53.263318
9	2	/	2026-04-07 07:34:53.241148	2026-04-07 07:34:53.366951
10	2	/	2026-04-07 07:34:53.293775	2026-04-07 07:34:53.419064
11	2	/	2026-04-07 07:34:54.183627	2026-04-07 07:34:54.280612
\.


--
-- Data for Name: users; Type: TABLE DATA; Schema: public; Owner: lifehub
--

COPY public.users (id, name, email, encrypted_password, reset_password_token, reset_password_sent_at, remember_created_at, jti, created_at, updated_at) FROM stdin;
1	LEE JONGIN	test@example.com	$2a$12$kd1sQcE8wqwqk2XbUFU1xOBWUYf2BTOy10zxp/QXajpQT9pttA/OO	\N	\N	\N	1697fb12-f613-4649-af51-00215aadbe4f	2026-04-05 12:13:08.476492	2026-04-05 12:13:08.476492
2	lee	qwe@qwe.qwe	$2a$12$U.EPLzfL1FTGKxX0CHLu8.txohrM0wVo8aCVxdAvD4WMG9FvPZ0Ba	\N	\N	\N	518aedaf-2b82-4cb2-b295-d4aa4f29c184	2026-04-05 12:33:33.61937	2026-04-06 16:00:03.746566
\.


--
-- Name: active_storage_attachments_id_seq; Type: SEQUENCE SET; Schema: public; Owner: lifehub
--

SELECT pg_catalog.setval('public.active_storage_attachments_id_seq', 11, true);


--
-- Name: active_storage_blobs_id_seq; Type: SEQUENCE SET; Schema: public; Owner: lifehub
--

SELECT pg_catalog.setval('public.active_storage_blobs_id_seq', 11, true);


--
-- Name: active_storage_variant_records_id_seq; Type: SEQUENCE SET; Schema: public; Owner: lifehub
--

SELECT pg_catalog.setval('public.active_storage_variant_records_id_seq', 1, false);


--
-- Name: asset_items_id_seq; Type: SEQUENCE SET; Schema: public; Owner: lifehub
--

SELECT pg_catalog.setval('public.asset_items_id_seq', 9, true);


--
-- Name: asset_snapshots_id_seq; Type: SEQUENCE SET; Schema: public; Owner: lifehub
--

SELECT pg_catalog.setval('public.asset_snapshots_id_seq', 61, true);


--
-- Name: memos_id_seq; Type: SEQUENCE SET; Schema: public; Owner: lifehub
--

SELECT pg_catalog.setval('public.memos_id_seq', 9, true);


--
-- Name: transactions_id_seq; Type: SEQUENCE SET; Schema: public; Owner: lifehub
--

SELECT pg_catalog.setval('public.transactions_id_seq', 1, false);


--
-- Name: user_files_id_seq; Type: SEQUENCE SET; Schema: public; Owner: lifehub
--

SELECT pg_catalog.setval('public.user_files_id_seq', 11, true);


--
-- Name: users_id_seq; Type: SEQUENCE SET; Schema: public; Owner: lifehub
--

SELECT pg_catalog.setval('public.users_id_seq', 2, true);


--
-- Name: active_storage_attachments active_storage_attachments_pkey; Type: CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.active_storage_attachments
    ADD CONSTRAINT active_storage_attachments_pkey PRIMARY KEY (id);


--
-- Name: active_storage_blobs active_storage_blobs_pkey; Type: CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.active_storage_blobs
    ADD CONSTRAINT active_storage_blobs_pkey PRIMARY KEY (id);


--
-- Name: active_storage_variant_records active_storage_variant_records_pkey; Type: CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.active_storage_variant_records
    ADD CONSTRAINT active_storage_variant_records_pkey PRIMARY KEY (id);


--
-- Name: ar_internal_metadata ar_internal_metadata_pkey; Type: CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.ar_internal_metadata
    ADD CONSTRAINT ar_internal_metadata_pkey PRIMARY KEY (key);


--
-- Name: asset_items asset_items_pkey; Type: CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.asset_items
    ADD CONSTRAINT asset_items_pkey PRIMARY KEY (id);


--
-- Name: asset_snapshots asset_snapshots_pkey; Type: CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.asset_snapshots
    ADD CONSTRAINT asset_snapshots_pkey PRIMARY KEY (id);


--
-- Name: memos memos_pkey; Type: CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.memos
    ADD CONSTRAINT memos_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (version);


--
-- Name: transactions transactions_pkey; Type: CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.transactions
    ADD CONSTRAINT transactions_pkey PRIMARY KEY (id);


--
-- Name: user_files user_files_pkey; Type: CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.user_files
    ADD CONSTRAINT user_files_pkey PRIMARY KEY (id);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: index_active_storage_attachments_on_blob_id; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE INDEX index_active_storage_attachments_on_blob_id ON public.active_storage_attachments USING btree (blob_id);


--
-- Name: index_active_storage_attachments_uniqueness; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE UNIQUE INDEX index_active_storage_attachments_uniqueness ON public.active_storage_attachments USING btree (record_type, record_id, name, blob_id);


--
-- Name: index_active_storage_blobs_on_key; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE UNIQUE INDEX index_active_storage_blobs_on_key ON public.active_storage_blobs USING btree (key);


--
-- Name: index_active_storage_variant_records_uniqueness; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE UNIQUE INDEX index_active_storage_variant_records_uniqueness ON public.active_storage_variant_records USING btree (blob_id, variation_digest);


--
-- Name: index_asset_items_on_user_id; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE INDEX index_asset_items_on_user_id ON public.asset_items USING btree (user_id);


--
-- Name: index_asset_items_on_user_id_and_name; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE UNIQUE INDEX index_asset_items_on_user_id_and_name ON public.asset_items USING btree (user_id, name);


--
-- Name: index_asset_snapshots_on_asset_item_id; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE INDEX index_asset_snapshots_on_asset_item_id ON public.asset_snapshots USING btree (asset_item_id);


--
-- Name: index_asset_snapshots_on_asset_item_id_and_recorded_on; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE UNIQUE INDEX index_asset_snapshots_on_asset_item_id_and_recorded_on ON public.asset_snapshots USING btree (asset_item_id, recorded_on);


--
-- Name: index_asset_snapshots_on_recorded_on; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE INDEX index_asset_snapshots_on_recorded_on ON public.asset_snapshots USING btree (recorded_on);


--
-- Name: index_memos_on_deadline_at; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE INDEX index_memos_on_deadline_at ON public.memos USING btree (deadline_at);


--
-- Name: index_memos_on_memo_type; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE INDEX index_memos_on_memo_type ON public.memos USING btree (memo_type);


--
-- Name: index_memos_on_pinned; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE INDEX index_memos_on_pinned ON public.memos USING btree (pinned);


--
-- Name: index_memos_on_user_id; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE INDEX index_memos_on_user_id ON public.memos USING btree (user_id);


--
-- Name: index_memos_on_user_id_and_memo_type_and_deadline_at; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE INDEX index_memos_on_user_id_and_memo_type_and_deadline_at ON public.memos USING btree (user_id, memo_type, deadline_at);


--
-- Name: index_memos_on_user_id_and_updated_at; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE INDEX index_memos_on_user_id_and_updated_at ON public.memos USING btree (user_id, updated_at);


--
-- Name: index_transactions_on_transaction_type; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE INDEX index_transactions_on_transaction_type ON public.transactions USING btree (transaction_type);


--
-- Name: index_transactions_on_user_id; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE INDEX index_transactions_on_user_id ON public.transactions USING btree (user_id);


--
-- Name: index_transactions_on_user_id_and_date; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE INDEX index_transactions_on_user_id_and_date ON public.transactions USING btree (user_id, date);


--
-- Name: index_user_files_on_user_id; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE INDEX index_user_files_on_user_id ON public.user_files USING btree (user_id);


--
-- Name: index_user_files_on_user_id_and_created_at; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE INDEX index_user_files_on_user_id_and_created_at ON public.user_files USING btree (user_id, created_at);


--
-- Name: index_users_on_email; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE UNIQUE INDEX index_users_on_email ON public.users USING btree (email);


--
-- Name: index_users_on_jti; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE UNIQUE INDEX index_users_on_jti ON public.users USING btree (jti);


--
-- Name: index_users_on_reset_password_token; Type: INDEX; Schema: public; Owner: lifehub
--

CREATE UNIQUE INDEX index_users_on_reset_password_token ON public.users USING btree (reset_password_token);


--
-- Name: user_files fk_rails_43d7c1bb88; Type: FK CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.user_files
    ADD CONSTRAINT fk_rails_43d7c1bb88 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: asset_snapshots fk_rails_5b1922a712; Type: FK CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.asset_snapshots
    ADD CONSTRAINT fk_rails_5b1922a712 FOREIGN KEY (asset_item_id) REFERENCES public.asset_items(id);


--
-- Name: transactions fk_rails_77364e6416; Type: FK CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.transactions
    ADD CONSTRAINT fk_rails_77364e6416 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: memos fk_rails_810c7371c7; Type: FK CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.memos
    ADD CONSTRAINT fk_rails_810c7371c7 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: asset_items fk_rails_87262b6939; Type: FK CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.asset_items
    ADD CONSTRAINT fk_rails_87262b6939 FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: active_storage_variant_records fk_rails_993965df05; Type: FK CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.active_storage_variant_records
    ADD CONSTRAINT fk_rails_993965df05 FOREIGN KEY (blob_id) REFERENCES public.active_storage_blobs(id);


--
-- Name: active_storage_attachments fk_rails_c3b3935057; Type: FK CONSTRAINT; Schema: public; Owner: lifehub
--

ALTER TABLE ONLY public.active_storage_attachments
    ADD CONSTRAINT fk_rails_c3b3935057 FOREIGN KEY (blob_id) REFERENCES public.active_storage_blobs(id);


--
-- PostgreSQL database dump complete
--

\unrestrict eS0wjCiXmU29HwSTq3Ki6Wt8TOnQ5EEZ4NJI4mJ2Swvuccao7Nfl84hfU172nrt

--
-- Database "postgres" dump
--

\connect postgres

--
-- PostgreSQL database dump
--

\restrict iI9JW3TENWYBQZbcdzjuCKn2MaJuFDMctwrazDapCkdg34AEcPYppYRZTVjUpTk

-- Dumped from database version 16.13
-- Dumped by pg_dump version 16.13

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- PostgreSQL database dump complete
--

\unrestrict iI9JW3TENWYBQZbcdzjuCKn2MaJuFDMctwrazDapCkdg34AEcPYppYRZTVjUpTk

--
-- PostgreSQL database cluster dump complete
--

