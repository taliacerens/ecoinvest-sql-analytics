import sqlite3
import random
import numpy as np
from datetime import datetime, timedelta
from faker import Faker

fake = Faker()
random.seed(42)
np.random.seed(42)

DB_PATH = "/home/claude/ecoinvest.db"
conn = sqlite3.connect(DB_PATH)
cur = conn.cursor()

# ── SCHEMA ──────────────────────────────────────────────────────────────────

cur.executescript("""
DROP TABLE IF EXISTS investors;
DROP TABLE IF EXISTS green_projects;
DROP TABLE IF EXISTS campaigns;
DROP TABLE IF EXISTS investments;
DROP TABLE IF EXISTS email_events;

CREATE TABLE investors (
    investor_id     INTEGER PRIMARY KEY,
    name            TEXT,
    email           TEXT,
    country         TEXT,
    age_group       TEXT,
    segment         TEXT,
    acquisition_channel TEXT,
    signup_date     DATE,
    is_active       INTEGER
);

CREATE TABLE green_projects (
    project_id      INTEGER PRIMARY KEY,
    project_name    TEXT,
    sector          TEXT,
    country         TEXT,
    esg_score       REAL,
    target_amount   REAL,
    raised_amount   REAL,
    expected_return REAL,
    start_date      DATE,
    status          TEXT
);

CREATE TABLE campaigns (
    campaign_id     INTEGER PRIMARY KEY,
    campaign_name   TEXT,
    channel         TEXT,
    start_date      DATE,
    end_date        DATE,
    budget          REAL,
    target_segment  TEXT,
    goal            TEXT
);

CREATE TABLE investments (
    investment_id   INTEGER PRIMARY KEY,
    investor_id     INTEGER,
    project_id      INTEGER,
    campaign_id     INTEGER,
    amount          REAL,
    investment_date DATE,
    status          TEXT,
    FOREIGN KEY (investor_id) REFERENCES investors(investor_id),
    FOREIGN KEY (project_id)  REFERENCES green_projects(project_id),
    FOREIGN KEY (campaign_id) REFERENCES campaigns(campaign_id)
);

CREATE TABLE email_events (
    event_id        INTEGER PRIMARY KEY,
    campaign_id     INTEGER,
    investor_id     INTEGER,
    event_type      TEXT,
    event_date      DATE,
    FOREIGN KEY (campaign_id) REFERENCES campaigns(campaign_id),
    FOREIGN KEY (investor_id) REFERENCES investors(investor_id)
);
""")

# ── HELPERS ──────────────────────────────────────────────────────────────────

def rand_date(start, end):
    delta = end - start
    return (start + timedelta(days=random.randint(0, delta.days))).strftime("%Y-%m-%d")

START = datetime(2022, 1, 1)
END   = datetime(2024, 12, 31)

# ── INVESTORS (800) ──────────────────────────────────────────────────────────

countries   = ["Germany", "France", "Netherlands", "Sweden", "UK", "USA", "Canada", "Australia"]
age_groups  = ["18-25", "26-35", "36-45", "46-55", "55+"]
segments    = ["Retail", "HNW", "Institutional", "Impact"]          # High-Net-Worth
channels    = ["Organic", "Paid Search", "Social Media", "Referral", "Email"]
age_w       = [0.10, 0.30, 0.28, 0.20, 0.12]
seg_w       = [0.50, 0.25, 0.15, 0.10]
chan_w      = [0.25, 0.20, 0.25, 0.15, 0.15]

investors = []
for i in range(1, 801):
    investors.append((
        i,
        fake.name(),
        fake.email(),
        random.choices(countries, k=1)[0],
        random.choices(age_groups, weights=age_w, k=1)[0],
        random.choices(segments,   weights=seg_w, k=1)[0],
        random.choices(channels,   weights=chan_w, k=1)[0],
        rand_date(START, END),
        random.choices([1, 0], weights=[0.82, 0.18], k=1)[0]
    ))

cur.executemany("INSERT INTO investors VALUES (?,?,?,?,?,?,?,?,?)", investors)

# ── GREEN PROJECTS (40) ──────────────────────────────────────────────────────

sectors = ["Solar Energy", "Wind Energy", "Green Bonds", "Sustainable Agriculture",
           "EV Infrastructure", "Carbon Credits", "Blue Economy", "Smart Cities"]

project_names = [
    "SunVault Solar Farm", "Nordic Wind Array", "Rhine Valley Green Bond",
    "AgriCircle Fund", "EV FastGrid Europe", "CarbonNeutral Token",
    "AquaFund Atlantic", "SmartMesh Berlin", "Sahara Solar Initiative",
    "Baltic Offshore Wind", "Alpine Hydro Bond", "GreenRoot Agriculture",
    "E-Mobility Hub Paris", "Reforestation Credits Brazil", "CoastalBlue Portugal",
    "UrbanSolar Istanbul", "FarmTech Netherlands", "NordBond Green",
    "CityGrid Stockholm", "SeaWind Scotland", "DeepBlue Pacific",
    "GrainCircle Ukraine", "SolarEdge Morocco", "TerraCarbon Kenya",
    "CleanPort Rotterdam", "WaterSmart Israel", "GreenRoof Tokyo",
    "WindRidge Denmark", "SolarHub Australia", "MicroGrid Tanzania",
    "BlueBond Singapore", "SmartFarm Poland", "CarbonLeaf Indonesia",
    "OceanFlow Norway", "HydroVault Canada", "EcoLink Vietnam",
    "SolarPeak Spain", "AgriBond Italy", "WindPulse Germany", "GreenCity UAE"
]

projects = []
for i in range(1, 41):
    target = round(random.uniform(500_000, 10_000_000), 2)
    pct    = random.uniform(0.30, 1.05)
    raised = round(min(target, target * pct), 2)
    esg    = round(random.uniform(55, 98), 1)
    ret    = round(random.uniform(3.5, 12.0), 2)
    proj_start = rand_date(START, datetime(2024, 6, 1))
    status = "Fully Funded" if raised >= target else random.choice(["Active", "Active", "Closed"])
    projects.append((
        i, project_names[i-1],
        random.choice(sectors),
        random.choices(countries, k=1)[0],
        esg, target, raised, ret, proj_start, status
    ))

cur.executemany("INSERT INTO green_projects VALUES (?,?,?,?,?,?,?,?,?,?)", projects)

# ── CAMPAIGNS (20) ───────────────────────────────────────────────────────────

campaign_data = [
    ("Spring Green Launch", "Email",        "2022-03-01", "2022-03-31", 8000,   "Retail",        "Acquisition"),
    ("ESG Awareness Q2",   "Social Media",  "2022-04-01", "2022-05-15", 12000,  "Impact",        "Awareness"),
    ("HNW Outreach 2022",  "Direct Mail",   "2022-05-01", "2022-06-30", 25000,  "HNW",           "Acquisition"),
    ("Summer Invest",      "Paid Search",   "2022-06-01", "2022-08-31", 15000,  "Retail",        "Conversion"),
    ("Green October",      "Email",         "2022-10-01", "2022-10-31", 9000,   "Retail",        "Retention"),
    ("Year-End Impact",    "Social Media",  "2022-11-01", "2022-12-31", 18000,  "Impact",        "Conversion"),
    ("New Year ESG",       "Email",         "2023-01-05", "2023-01-31", 7500,   "Retail",        "Acquisition"),
    ("Institutional Q1",   "Direct Mail",   "2023-02-01", "2023-03-31", 40000,  "Institutional", "Acquisition"),
    ("Carbon Credits Push","Paid Search",   "2023-03-15", "2023-04-30", 11000,  "Impact",        "Awareness"),
    ("Spring Reactivation","Email",         "2023-04-01", "2023-04-30", 6000,   "Retail",        "Reactivation"),
    ("EV Infra Series",    "Social Media",  "2023-05-01", "2023-06-30", 14000,  "Retail",        "Conversion"),
    ("HNW Summer",         "Direct Mail",   "2023-07-01", "2023-08-31", 30000,  "HNW",           "Retention"),
    ("Global ESG Day",     "Social Media",  "2023-09-01", "2023-09-30", 20000,  "Impact",        "Awareness"),
    ("Q4 Green Push",      "Paid Search",   "2023-10-01", "2023-11-30", 13000,  "Retail",        "Conversion"),
    ("Institutional Year-End","Direct Mail","2023-11-15", "2023-12-31", 50000,  "Institutional", "Retention"),
    ("2024 Kickoff",       "Email",         "2024-01-05", "2024-01-31", 9500,   "Retail",        "Acquisition"),
    ("Solar Surge",        "Paid Search",   "2024-02-01", "2024-03-31", 17000,  "Retail",        "Conversion"),
    ("Impact Q2 2024",     "Social Media",  "2024-04-01", "2024-05-31", 22000,  "Impact",        "Conversion"),
    ("HNW Spring 2024",    "Direct Mail",   "2024-03-01", "2024-04-30", 35000,  "HNW",           "Acquisition"),
    ("Mid-Year Reactivation","Email",       "2024-06-01", "2024-07-31", 8000,   "Retail",        "Reactivation"),
]

campaigns = []
for i, c in enumerate(campaign_data, 1):
    campaigns.append((i,) + c)

cur.executemany("INSERT INTO campaigns VALUES (?,?,?,?,?,?,?,?)", campaigns)

# ── INVESTMENTS (3000) ───────────────────────────────────────────────────────

# Segment → typical investment range
seg_ranges = {
    "Retail":        (500,   5_000),
    "HNW":           (10_000, 150_000),
    "Institutional": (100_000, 1_000_000),
    "Impact":        (1_000,  20_000),
}

investments = []
inv_id = 1

for investor in investors:
    inv_id_inv, _, _, _, _, segment, _, signup_str, is_active = investor
    signup = datetime.strptime(signup_str, "%Y-%m-%d")
    n_investments = np.random.poisson(3.5 if is_active else 1)
    n_investments = max(0, min(n_investments, 12))

    used_campaigns = set()
    for _ in range(n_investments):
        proj_id = random.randint(1, 40)
        camp_id = random.choice([c[0] for c in campaigns])
        camp_start = datetime.strptime(campaigns[camp_id-1][3], "%Y-%m-%d")
        date_lo = max(signup, camp_start)
        date_hi = min(END, datetime.strptime(campaigns[camp_id-1][4], "%Y-%m-%d") + timedelta(days=60))
        if date_lo >= date_hi:
            date_hi = date_lo + timedelta(days=30)
        inv_date = rand_date(date_lo, date_hi)
        lo, hi = seg_ranges[segment]
        amount = round(random.uniform(lo, hi), 2)
        status = random.choices(["Completed", "Pending", "Cancelled"], weights=[0.88, 0.08, 0.04], k=1)[0]
        investments.append((inv_id, inv_id_inv, proj_id, camp_id, amount, inv_date, status))
        inv_id += 1

cur.executemany("INSERT INTO investments VALUES (?,?,?,?,?,?,?)", investments)

# ── EMAIL EVENTS ─────────────────────────────────────────────────────────────
# For email + paid-search campaigns: sent → open → click → invest funnel

email_camp_ids = [c[0] for c in campaigns if c[2] in ("Email", "Paid Search", "Social Media")]
event_types = ["sent", "opened", "clicked", "converted"]

events = []
ev_id = 1
for camp_id in email_camp_ids:
    camp = campaigns[camp_id - 1]
    c_start = datetime.strptime(camp[3], "%Y-%m-%d")
    c_end   = datetime.strptime(camp[4], "%Y-%m-%d")
    target_seg = camp[6]

    pool = [inv for inv in investors if inv[5] == target_seg or random.random() < 0.2]
    sample_size = random.randint(80, 200)
    selected = random.sample(pool, min(sample_size, len(pool)))

    for inv in selected:
        inv_id_e = inv[0]
        # sent
        sent_date = rand_date(c_start, c_end)
        events.append((ev_id, camp_id, inv_id_e, "sent", sent_date))
        ev_id += 1

        # open rate ~45%
        if random.random() < 0.45:
            open_date = (datetime.strptime(sent_date, "%Y-%m-%d") + timedelta(days=random.randint(0, 3))).strftime("%Y-%m-%d")
            events.append((ev_id, camp_id, inv_id_e, "opened", open_date))
            ev_id += 1

            # click rate ~35% of openers
            if random.random() < 0.35:
                click_date = (datetime.strptime(open_date, "%Y-%m-%d") + timedelta(days=random.randint(0, 2))).strftime("%Y-%m-%d")
                events.append((ev_id, camp_id, inv_id_e, "clicked", click_date))
                ev_id += 1

                # convert rate ~22% of clickers
                if random.random() < 0.22:
                    conv_date = (datetime.strptime(click_date, "%Y-%m-%d") + timedelta(days=random.randint(1, 7))).strftime("%Y-%m-%d")
                    events.append((ev_id, camp_id, inv_id_e, "converted", conv_date))
                    ev_id += 1

cur.executemany("INSERT INTO email_events VALUES (?,?,?,?,?)", events)

conn.commit()
conn.close()

# ── SUMMARY ──────────────────────────────────────────────────────────────────
conn2 = sqlite3.connect(DB_PATH)
c2 = conn2.cursor()
for table in ["investors", "green_projects", "campaigns", "investments", "email_events"]:
    c2.execute(f"SELECT COUNT(*) FROM {table}")
    print(f"  {table:<20} → {c2.fetchone()[0]:>6} rows")
conn2.close()
print(f"\n✅  ecoinvest.db hazır!")
