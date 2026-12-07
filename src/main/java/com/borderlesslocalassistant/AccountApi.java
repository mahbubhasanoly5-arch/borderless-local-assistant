package com.borderlesslocalassistant;

import com.sun.net.httpserver.*;
import java.io.*;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.security.*;
import java.util.*;
import java.util.concurrent.*;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.PBEKeySpec;

/** Email/password accounts and private bookmarks. Sessions are bearer tokens, never cookies. */
public final class AccountApi implements HttpHandler {
    private final AccountStore store;
    public AccountApi() { this(new AccountStore()); }
    AccountApi(AccountStore store) { this.store = store; }
    private static final SecureRandom RANDOM = new SecureRandom();
    private static final Semaphore PASSWORD_WORK = new Semaphore(2);
    private static final Map<String,long[]> ATTEMPTS = new ConcurrentHashMap<>();
    private static final String DUMMY_HASH = hashPassword("unused-login-timing-value");
    public static String hashPassword(String password) {
        byte[] salt=new byte[16]; RANDOM.nextBytes(salt);
        return "pbkdf2$600000$"+Base64.getEncoder().encodeToString(salt)+"$"+Base64.getEncoder().encodeToString(derive(password,salt,600000));
    }
    private static byte[] derive(String password,byte[] salt,int count) {
        var spec=new PBEKeySpec(password.toCharArray(),salt,count,256);
        try{return SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).getEncoded();}
        catch(GeneralSecurityException e){throw new IllegalStateException(e);}finally{spec.clearPassword();}
    }
    public static boolean verifyPassword(String password,String stored) {
        try{var parts=stored.split("\\$");return parts.length==4 && parts[0].equals("pbkdf2") && Integer.parseInt(parts[1])==600000 && MessageDigest.isEqual(Base64.getDecoder().decode(parts[3]),derive(password,Base64.getDecoder().decode(parts[2]),600000));}
        catch(RuntimeException e){return false;}
    }
    static String digest(String value) {
        try{return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8)));}
        catch(GeneralSecurityException e){throw new IllegalStateException(e);}
    }
    private static synchronized boolean allow(String key,int limit) {
        long now=System.currentTimeMillis();
        ATTEMPTS.entrySet().removeIf(e->e.getValue()[0]<now);
        if(ATTEMPTS.size()>10000)return false;
        var bucket=ATTEMPTS.computeIfAbsent(key,k->new long[]{now+900000,0});
        return ++bucket[1]<=limit;
    }
    static String quote(String value) {
        StringBuilder b=new StringBuilder("\"");
        for(char c:value.toCharArray())switch(c){case '"'->b.append("\\\"");case '\\'->b.append("\\\\");default->{if(c<32)b.append(String.format("\\u%04x",(int)c));else b.append(c);}}
        return b.append('"').toString();
    }
    private static void send(HttpExchange x,int status,String json)throws IOException {
        x.getResponseHeaders().set("Content-Type","application/json; charset=utf-8");
        x.getResponseHeaders().set("Cache-Control","no-store");x.getResponseHeaders().set("X-Content-Type-Options","nosniff");
        byte[] bytes=json.getBytes(StandardCharsets.UTF_8);x.sendResponseHeaders(status,bytes.length);x.getResponseBody().write(bytes);
    }
    private static void error(HttpExchange x,int status,String text)throws IOException{send(x,status,"{\"error\":"+quote(text)+"}");}
    private static String required(Map<String,String> f,String field,int max) {
        String value=f.getOrDefault(field,"");if(value.isBlank() || value.length()>max)throw new IllegalArgumentException("Invalid "+field+".");return value;
    }
    @Override public void handle(HttpExchange x)throws IOException {
        boolean permit=false;
        try {
            String origin=x.getRequestHeaders().getFirst("Origin");
            // Native clients send no Origin. Never enable wildcard credential access for browsers.
            if(origin!=null && !origin.equals("https://mahbubhasanoly5-arch.github.io")){error(x,403,"Origin not allowed.");return;}
            String path=x.getRequestURI().getPath();
            if(!Set.of("/api/account/register","/api/account/login","/api/account/logout","/api/account/delete","/api/account/bookmarks").contains(path)){error(x,404,"Not found.");return;}
            String method=x.getRequestMethod();
            if(!(method.equals("GET")&&path.endsWith("/bookmarks")) && !method.equals("POST")){error(x,405,"Method not allowed.");return;}
            Map<String,String> form=new HashMap<>();
            if(method.equals("POST")) {
                String content=x.getRequestHeaders().getFirst("Content-Type");
                if(content==null || !content.startsWith("application/x-www-form-urlencoded")){error(x,415,"Use form encoding.");return;}
                byte[] bytes=x.getRequestBody().readNBytes(24001);if(bytes.length>24000){error(x,413,"Request too large.");return;}
                for(String pair:new String(bytes,StandardCharsets.UTF_8).split("&")){String[] p=pair.split("=",2);if(p.length==2)form.put(URLDecoder.decode(p[0],StandardCharsets.UTF_8),URLDecoder.decode(p[1],StandardCharsets.UTF_8));}
            }
            if(path.endsWith("/register")||path.endsWith("/login")) {
                String email=required(form,"email",254).trim().toLowerCase(Locale.ROOT);
                String password=required(form,"password",128);
                if(!email.matches("[^\\s@]+@[^\\s@]+\\.[^\\s@]+") || password.length()<12){error(x,400,"Use a valid email and a password of 12–128 characters.");return;}
                String ip=x.getRemoteAddress().getAddress().getHostAddress();
                if(!allow("ip:"+ip,120)||!allow("email:"+digest(email),20)){error(x,429,"Too many attempts. Try again in 15 minutes.");return;}
                permit=PASSWORD_WORK.tryAcquire();if(!permit){error(x,429,"Please try again shortly.");return;}
                AccountStore.User user=store.find(email);
                if(path.endsWith("/register")) {
                    if(user!=null){verifyPassword(password,DUMMY_HASH);error(x,409,"Unable to create account. Try signing in or use a different email.");return;}
                    user=store.create(email,hashPassword(password));
                } else if(!verifyPassword(password,user==null?DUMMY_HASH:user.hash()) || user==null) {error(x,401,"Email or password is incorrect.");return;}
                byte[] bytes=new byte[32];RANDOM.nextBytes(bytes);String token=Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
                store.session(digest(token),user.id(),System.currentTimeMillis()+86400000L);
                send(x,200,"{\"email\":"+quote(user.email())+",\"token\":"+quote(token)+"}");return;
            }
            String bearer=x.getRequestHeaders().getFirst("Authorization");
            if(bearer==null || !bearer.matches("Bearer [A-Za-z0-9_-]{43}")){error(x,401,"Sign in to continue.");return;}
            String tokenHash=digest(bearer.substring(7));var user=store.authenticate(tokenHash);
            if(user==null){error(x,401,"Session expired. Sign in again.");return;}
            if(path.endsWith("/logout")){store.logout(tokenHash);send(x,200,"{}");return;}
            if(path.endsWith("/delete")){
                String password=required(form,"password",128);
                if(!allow("delete:"+user.id(),10)){error(x,429,"Too many attempts. Try again later.");return;}
                permit=PASSWORD_WORK.tryAcquire();if(!permit){error(x,429,"Try again shortly.");return;}
                if(!verifyPassword(password,user.hash())){error(x,403,"Password is incorrect.");return;}
                store.delete(user);send(x,200,"{}");return;
            }
            if(method.equals("GET")){send(x,200,"["+String.join(",",store.bookmarks(user.id()).stream().map(AccountApi::quote).toList())+"]");return;}
            String key=required(form,"key",1000);
            if(!allow("bookmarks:"+user.id(),300)){error(x,429,"Too many changes. Try again later.");return;}
            boolean remove="remove".equals(form.get("action"));
            String payload=remove?"":required(form,"payload",10000);
            store.bookmark(user.id(),digest(key),payload,remove);send(x,200,"{}");
        }catch(IllegalArgumentException e){error(x,400,e.getMessage());}
        catch(Exception e){error(x,503,"Account service is temporarily unavailable. Please try again later.");}
        finally{if(permit)PASSWORD_WORK.release();x.close();}
    }
}
