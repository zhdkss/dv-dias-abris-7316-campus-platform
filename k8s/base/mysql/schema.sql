-- Tables of the app, created by the admin role. The app (app_rw) only reads
-- and writes rows, so it needs no CREATE or ALTER privilege.
-- Must match app/db.py.
CREATE TABLE IF NOT EXISTS items (
    id              INT          NOT NULL AUTO_INCREMENT,
    title           VARCHAR(200) NOT NULL,
    description     TEXT         NOT NULL,
    players         INT          NULL,
    created_at      DATETIME     NOT NULL,
    attachment_key  VARCHAR(300) NULL,
    attachment_name VARCHAR(200) NULL,
    attachment_type VARCHAR(100) NULL,
    PRIMARY KEY (id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;
