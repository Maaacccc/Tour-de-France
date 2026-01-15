-- Make sure there is no duplicated table

DROP TABLE IF EXISTS award_team CASCADE;
DROP TABLE IF EXISTS award_rider CASCADE;
DROP TABLE IF EXISTS country CASCADE;
DROP TABLE IF EXISTS rider CASCADE;
DROP TABLE IF EXISTS team CASCADE;
DROP TABLE IF EXISTS location CASCADE;
DROP TABLE IF EXISTS stage CASCADE;
DROP TABLE IF EXISTS results CASCADE;
DROP TABLE IF EXISTS exits CASCADE;
DROP TABLE IF EXISTS classification_award CASCADE;
DROP FUNCTION IF EXISTS check_stage_same_iso() CASCADE;

-- Create tables

CREATE TABLE country(
	ISO		TEXT PRIMARY KEY,
	c_name	TEXT NOT NULL,
    CONSTRAINT iso_format CHECK (ISO ~ '^[A-Z]{3}$') -- Check ISO format
);

CREATE TABLE team(
	t_name	TEXT PRIMARY KEY,
	t_ISO	TEXT NOT NULL REFERENCES country(ISO)
	  ON UPDATE CASCADE ON DELETE SET NULL
);

CREATE TABLE rider (
	bib		INT PRIMARY KEY,
	r_name	TEXT NOT NULL,
	dob		DATE NOT NULL,
	r_team	TEXT NOT NULL REFERENCES team(t_name)
	  ON UPDATE CASCADE ON DELETE CASCADE,
	r_ISO	TEXT REFERENCES country(ISO)
	  ON UPDATE CASCADE ON DELETE SET NULL
);

CREATE TABLE location(
	l_name	TEXT PRIMARY KEY,
	l_ISO	TEXT NOT NULL REFERENCES country(ISO)
	  ON UPDATE CASCADE ON DELETE CASCADE
);

CREATE TABLE stage(
	date		DATE PRIMARY KEY,
	type		TEXT NOT NULL,
	length		FLOAT NOT NULL,
	start_loc	TEXT REFERENCES location(l_name)
	  ON UPDATE CASCADE ON DELETE CASCADE,
	end_loc		TEXT REFERENCES location(l_name)
	  ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT stage_type_check CHECK (type IN ('flat', 'hilly', 'mountain', 'individual time-trial'))
);

CREATE TABLE results(
	bib			INT REFERENCES rider(bib)
	  ON UPDATE CASCADE ON DELETE CASCADE,
	stage_date	DATE REFERENCES stage(date)
	  ON UPDATE CASCADE ON DELETE CASCADE,
	total_time	INT NOT NULL,
	rank		INT NOT NULL,
	bonus		INT NOT NULL,
	penalty		INT NOT NULL,
	PRIMARY KEY (bib, stage_date)
);

CREATE TABLE exits(
	bib			INT PRIMARY KEY REFERENCES rider(bib)
	  ON UPDATE CASCADE ON DELETE CASCADE,
	stage_date	DATE REFERENCES stage(date)
	  ON UPDATE CASCADE ON DELETE CASCADE,
	reason		TEXT
);

CREATE TABLE classification_award(
	classification	TEXT,
	award			TEXT,	
	PRIMARY KEY(classification, award)
);

CREATE TABLE award_team(
	classification	TEXT,
	award			TEXT,	
	t_name 			TEXT REFERENCES team(t_name)
	  ON UPDATE CASCADE ON DELETE CASCADE,
	PRIMARY KEY(classification, award, t_name),
	FOREIGN KEY (classification, award) REFERENCES classification_award(classification, award)
	  ON UPDATE CASCADE ON DELETE CASCADE
);

CREATE TABLE award_rider(
	classification	TEXT,
	award			TEXT,	
	bib 			INT REFERENCES rider(bib)
	  ON UPDATE CASCADE ON DELETE CASCADE,
	PRIMARY KEY(classification, award, bib),
	FOREIGN KEY (classification, award) REFERENCES classification_award(classification, award)
	  ON UPDATE CASCADE ON DELETE CASCADE
);

-- Create triggers to make sure both start_loc and end_loc of a stage belongs to a same country
CREATE FUNCTION check_stage_same_iso() RETURNS trigger AS $$
BEGIN
    IF (SELECT l_ISO FROM location WHERE l_name = NEW.start_loc) 
       <> (SELECT l_ISO FROM location WHERE l_name = NEW.end_loc) THEN
        RAISE EXCEPTION 'Start and end locations must be in the same country';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER stage_iso_trigger
BEFORE INSERT OR UPDATE ON stage
FOR EACH ROW EXECUTE FUNCTION check_stage_same_iso();

