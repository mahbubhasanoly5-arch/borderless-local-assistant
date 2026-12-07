package com.borderlesslocalassistant;

import java.sql.*;
import java.util.*;

/** Parameterised, owner-scoped persistence. No password or bearer token is stored in plain text. */
public final class AccountStore {
    @FunctionalInterface interface Connections { Connection open() throws Exception; }
    private final Connections connections;
    public AccountStore() { this(DatabaseConnection::open); }
    AccountStore(Connections connections) { this.connections = connections; }
    private volatile boolean ready;
    private synchronized void schema() throws Exception {
        if (ready) return;
        try (var c = connections.open(); var s = c.createStatement()) {
            s.executeUpdate("CREATE TABLE IF NOT EXISTS app_accounts (id VARCHAR(36) PRIMARY KEY, email VARCHAR(254) NOT NULL UNIQUE, password_hash VARCHAR(512) NOT NULL)");
            s.executeUpdate("CREATE TABLE IF NOT EXISTS app_sessions (token_hash CHAR(64) PRIMARY KEY, user_id VARCHAR(36) NOT NULL, expires_at BIGINT NOT NULL, INDEX(user_id))");
            s.executeUpdate("CREATE TABLE IF NOT EXISTS app_bookmarks (user_id VARCHAR(36) NOT NULL, entry_key CHAR(64) NOT NULL, payload TEXT NOT NULL, PRIMARY KEY(user_id, entry_key))");
        }
        ready = true;
    }
    public record User(String id, String email, String hash) {}
    public User find(String email) throws Exception {
        schema();
        try (var c = connections.open(); var p = c.prepareStatement("SELECT id,email,password_hash FROM app_accounts WHERE email=?")) {
            p.setString(1,email); try (var r=p.executeQuery()) { return r.next()?new User(r.getString(1),r.getString(2),r.getString(3)):null; }
        }
    }
    public User create(String email, String hash) throws Exception {
        schema(); var user = new User(UUID.randomUUID().toString(),email,hash);
        try (var c = connections.open(); var p=c.prepareStatement("INSERT INTO app_accounts(id,email,password_hash) VALUES(?,?,?)")) {
            p.setString(1,user.id()); p.setString(2,email); p.setString(3,hash); p.executeUpdate();
        }
        return user;
    }
    public void session(String digest, String userId, long expires) throws Exception {
        schema();
        try (var c=connections.open()) {
            try(var p=c.prepareStatement("DELETE FROM app_sessions WHERE expires_at<?")){p.setLong(1,System.currentTimeMillis());p.executeUpdate();}
            try(var p=c.prepareStatement("INSERT INTO app_sessions(token_hash,user_id,expires_at) VALUES(?,?,?)")){p.setString(1,digest);p.setString(2,userId);p.setLong(3,expires);p.executeUpdate();}
        }
    }
    public User authenticate(String digest) throws Exception {
        schema();
        try(var c=connections.open(); var p=c.prepareStatement("SELECT a.id,a.email,a.password_hash FROM app_accounts a JOIN app_sessions s ON a.id=s.user_id WHERE s.token_hash=? AND s.expires_at>?")) {
            p.setString(1,digest);p.setLong(2,System.currentTimeMillis());try(var r=p.executeQuery()){return r.next()?new User(r.getString(1),r.getString(2),r.getString(3)):null;}
        }
    }
    public void logout(String digest) throws Exception {
        try(var c=connections.open();var p=c.prepareStatement("DELETE FROM app_sessions WHERE token_hash=?")){p.setString(1,digest);p.executeUpdate();}
    }
    public List<String> bookmarks(String userId) throws Exception {
        schema(); var rows=new ArrayList<String>();
        try(var c=connections.open();var p=c.prepareStatement("SELECT payload FROM app_bookmarks WHERE user_id=? ORDER BY entry_key")){
            p.setString(1,userId);try(var r=p.executeQuery()){while(r.next())rows.add(r.getString(1));}
        }return rows;
    }
    public void bookmark(String userId,String key,String payload,boolean remove) throws Exception {
        schema();
        try(var c=connections.open()) {
            // Serialise writes for one account, so concurrent requests cannot exceed the limit.
            c.setAutoCommit(false);
            try {
                try(var p=c.prepareStatement("SELECT id FROM app_accounts WHERE id=? FOR UPDATE")){p.setString(1,userId);try(var r=p.executeQuery()){if(!r.next())throw new IllegalArgumentException("Account unavailable.");}}
                try(var p=c.prepareStatement("DELETE FROM app_bookmarks WHERE user_id=? AND entry_key=?")){p.setString(1,userId);p.setString(2,key);p.executeUpdate();}
                if(!remove) {
                    try(var p=c.prepareStatement("SELECT COUNT(*) FROM app_bookmarks WHERE user_id=?")){p.setString(1,userId);try(var r=p.executeQuery()){r.next();if(r.getInt(1)>=500)throw new IllegalArgumentException("Bookmark limit reached (500).");}}
                    try(var p=c.prepareStatement("INSERT INTO app_bookmarks(user_id,entry_key,payload) VALUES(?,?,?)")){p.setString(1,userId);p.setString(2,key);p.setString(3,payload);p.executeUpdate();}
                }
                c.commit();
            }catch(Exception e){c.rollback();throw e;}
        }
    }
    public void delete(User user) throws Exception {
        try(var c=connections.open()) {
            c.setAutoCommit(false);
            try {
                try(var p=c.prepareStatement("SELECT id FROM app_accounts WHERE id=? FOR UPDATE")){p.setString(1,user.id());try(var r=p.executeQuery()){if(!r.next())throw new IllegalArgumentException("Account unavailable.");}}
                for(String sql:List.of("DELETE FROM app_bookmarks WHERE user_id=?","DELETE FROM app_sessions WHERE user_id=?","DELETE FROM app_accounts WHERE id=?"))
                    try(var p=c.prepareStatement(sql)){p.setString(1,user.id());p.executeUpdate();}
                c.commit();
            }catch(Exception e){c.rollback();throw e;}
        }
    }
}
