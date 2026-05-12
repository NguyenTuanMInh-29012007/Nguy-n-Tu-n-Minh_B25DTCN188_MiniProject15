DROP DATABASE IF EXISTS mini_social_network;
CREATE DATABASE mini_social_network;
USE mini_social_network;

-- bảng users
CREATE TABLE users (
    user_id INT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(50) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- bảng posts
CREATE TABLE posts (
    post_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT,
    content TEXT NOT NULL,
    like_count INT DEFAULT 0,
    comment_count INT DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (user_id)
    REFERENCES users(user_id)
);

-- fulltext search
CREATE FULLTEXT INDEX idx_posts_content
ON posts(content);

-- bảng comments
CREATE TABLE comments (
    comment_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT,
    user_id INT,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (post_id)
    REFERENCES posts(post_id),

    FOREIGN KEY (user_id)
    REFERENCES users(user_id)
);

-- bảng likes
CREATE TABLE likes (
    like_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT,
    post_id INT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    UNIQUE(user_id, post_id),

    FOREIGN KEY (user_id)
    REFERENCES users(user_id),

    FOREIGN KEY (post_id)
    REFERENCES posts(post_id)
);

-- bảng friends
CREATE TABLE friends (
    friendship_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT,
    friend_id INT,
    status VARCHAR(20) DEFAULT 'pending',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (user_id)
    REFERENCES users(user_id),

    FOREIGN KEY (friend_id)
    REFERENCES users(user_id)
);

-- bảng log
CREATE TABLE post_logs (
    log_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT,
    post_content TEXT,
    deleted_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- users
INSERT INTO users(username, password, email)
VALUES
('alice', '123456', 'alice@gmail.com'),
('bob', '123456', 'bob@gmail.com'),
('charlie', '123456', 'charlie@gmail.com');

-- posts
INSERT INTO posts(user_id, content)
VALUES
(1, 'Hello from Alice'),
(2, 'Learning MySQL Trigger'),
(3, 'Database project is interesting');

-- likes
INSERT INTO likes(user_id, post_id)
VALUES
(2, 1),
(3, 1),
(1, 2);

-- comments
INSERT INTO comments(post_id, user_id, content)
VALUES
(1, 2, 'Nice post'),
(1, 3, 'Very good'),
(2, 1, 'Keep learning');

-- friends
INSERT INTO friends(user_id, friend_id, status)
VALUES
(1, 2, 'accepted'),
(1, 3, 'pending');


-- câu 1
CREATE VIEW view_user_info AS (
	SELECT user_id , username, email, created_at
    FROM users
);

SELECT * FROM view_user_info;


-- câu 2
DELIMITER //
CREATE PROCEDURE sp_add_user (
	IN p_username VARCHAR(50),
    IN p_password VARCHAR(255),
    IN p_email VARCHAR(100)
)
BEGIN
	IF EXISTS (
		SELECT 1
        FROM Users
        WHERE username = p_username
    ) THEN
		SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Tên đăng nhập đã tồn tại!';
	END IF;
    
    IF EXISTS (
		SELECT 1
        FROM Users
        WHERE email = p_email
    ) THEN
		SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Email đã tồn tại!';
	 END IF;
     
     INSERT INTO Users(username, password, email)
     VALUES (p_username, p_password, p_email);
     
     SELECT 'Thêm thành công';
END //
DELIMITER ;

CALL sp_add_user('Miu Le', '123456', 'miule@gmail.com');


-- Câu 3
-- tangw like
DELIMITER //
CREATE TRIGGER tg_after_like_insert
AFTER INSERT ON posts
FOR EACH ROW
BEGIN
	UPDATE posts
    SET like_count = like_count + 1
    WHERE post_id = NEW.post_id;
END //
DELIMITER ;

-- xóa like tự động
DELIMITER //
CREATE TRIGGER DeleteLikeCount
AFTER DELETE ON posts
FOR EACH ROW
BEGIN
	UPDATE posts
    SET like_count = CASE 
		WHEN like_count > 0 THEN like_count - 1
		ELSE 0
    END 
    WHERE post_id = OLD.post_id;
END //
DELIMITER ;


-- tự động tăng số đếm bình luận
DELIMITER //
CREATE TRIGGER increaseCommentCount
AFTER INSERT ON posts
FOR EACH ROW
BEGIN
	UPDATE posts
    SET comment_count = comment_count + 1
    WHERE post_id = NEW.post_id;
END //
DELIMITER ;

-- xóa bình luận
DELIMITER //
CREATE TRIGGER DeleteCommentCount
AFTER DELETE ON posts
FOR EACH ROW
BEGIN
	UPDATE Posts
    SET comment_count = CASE 
		WHEN comment_count > 0 THEN comment_count - 1 
		ELSE 0 
	END
    WHERE post_id = OLD.post_id;
END //
DELIMITER ;


-- Câu 4
CREATE VIEW sp_user_activity_report AS (
	SELECT u.user_id , u.username, COUNT(p.post_id) as 'Tổng số bài viết', COUNT(l.like_id) as 'Tổng số like', COUNT(c.comment_id) as 'Tổng số Comment'
    FROM Users u
    LEFT JOIN posts p ON p.user_id = u.user_id
    LEFT JOIN likes l ON l.user_id = u.user_id
    LEFT JOIN comments c ON c.user_id = u.user_id
    GROUP BY u.user_id , u.username
);

SELECT * FROM sp_user_activity_report;


-- câu 5
DELIMITER //
CREATE PROCEDURE deleteAcountUser(IN p_user_id INT)
BEGIN
	DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN 
		ROLLBACK;
        SELECT 'Lỗi: Không thể xóa người dùng' AS MESSAGE;
	END;

	START TRANSACTION;
    
    -- xóa like của người dùng đó
    DELETE FROM likes
    WHERE user_id = p_user_id;
    
    -- xóa comment
    DELETE FROM comments
    WHERE user_id = p_user_id;
    
    -- Xóa bạn 
    DELETE FROM friends
    WHERE user_id = p_user_id;
    
    -- xóa post
    DELETE FROM posts
    WHERE user_id = p_user_id;
    
    DELETE FROM users
    WHERE user_id = p_user_id;
    COMMIT;
END //
DELIMITER ;


-- Câu 6
DELIMITER //
CREATE TRIGGER tg_before_friend_insert
BEFORE INSERT ON  friends
FOR EACH ROW
BEGIN
	IF NEW.user_id = NEW.friend_id THEN
		SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Lỗi: Bạn không thể tự kết bạn với chính mình!';
	END IF;
    
    IF EXISTS(
		SELECT 1
        FROM friends
        WHERE user_id = NEW.user_id AND friend_id = NEW.friend_id
    ) THEN 
		SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Lỗi: Lời mới kết bạn này đã tồn tại!';
	END IF;
    
    IF EXISTS(
		SELECT 1
        FROM friends
        WHERE user_id = NEW.friend_id AND friend_id = NEW.user_id
    ) THEN 
		SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Lỗi: đã có lời mới kết bạn có sẵn rồi!';
	END IF;
    
END //
DELIMITER ;


SELECT * FROM users;
SELECT * FROM posts;
SELECT * FROM likes;
SELECT * FROM comments;
SELECT * FROM friends;
SELECT * FROM post_logs;