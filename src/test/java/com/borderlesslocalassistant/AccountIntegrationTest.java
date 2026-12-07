package com.borderlesslocalassistant;

import com.sun.net.httpserver.HttpServer;
import java.net.*;
import java.net.http.*;
import java.nio.charset.StandardCharsets;
import java.sql.*;
import java.time.Duration;
import java.util.*;
import java.util.concurrent.Executors;
import java.util.regex.Pattern;

/** Standalone regression test using an isolated H2 database in MySQL mode, never the real database. */
public final class AccountIntegrationTest {
    static String base;
    static final HttpClient client=HttpClient.newHttpClient();
    static HttpResponse<String> call(String path,String token,Map<String,String> fields)throws Exception {
        var builder=HttpRequest.newBuilder(URI.create(base+path)).timeout(Duration.ofSeconds(30));
        if(token!=null)builder.header("Authorization","Bearer "+token);
        if(fields==null)builder.GET();else {
            String form=fields.entrySet().stream().map(e->URLEncoder.encode(e.getKey(),StandardCharsets.UTF_8)+"="+URLEncoder.encode(e.getValue(),StandardCharsets.UTF_8)).collect(java.util.stream.Collectors.joining("&"));
            builder.header("Content-Type","application/x-www-form-urlencoded").POST(HttpRequest.BodyPublishers.ofString(form));
        }
        return client.send(builder.build(),HttpResponse.BodyHandlers.ofString());
    }
    static void check(boolean value,String label){if(!value)throw new AssertionError(label);}
    static String token(HttpResponse<String> response){
        check(response.statusCode()==200,"Registration/login must succeed, got "+response.statusCode());
        var m=Pattern.compile("\"token\":\"([A-Za-z0-9_-]+)\"").matcher(response.body());check(m.find(),"Token missing");return m.group(1);
    }
    public static void main(String[] args)throws Exception {
        Class.forName("org.h2.Driver");
        String db="jdbc:h2:mem:account_test;MODE=MySQL;DB_CLOSE_DELAY=-1";
        var store=new AccountStore(()->DriverManager.getConnection(db));
        store.find("schema-test@example.invalid");
        var server=HttpServer.create(new InetSocketAddress("127.0.0.1",0),0);
        var executor=Executors.newFixedThreadPool(4);server.setExecutor(executor);
        server.createContext("/api/account",new AccountApi(store));server.start();
        base="http://127.0.0.1:"+server.getAddress().getPort()+"/api/account/";
        try {
            String password="temporary-test-password-123!";
            var alice=Map.of("email","alice@example.invalid","password",password);
            var bob=Map.of("email","bob@example.invalid","password",password);
            String a=token(call("register",null,alice)), b=token(call("register",null,bob));
            check(!store.find(alice.get("email")).hash().contains(password),"Never store plain passwords");
            check(!store.find(alice.get("email")).hash().equals(store.find(bob.get("email")).hash()),"Unique random salt per user");
            check(!AccountApi.verifyPassword("wrong-password-value",store.find(alice.get("email")).hash()),"Wrong password rejected");
            check(call("login",null,Map.of("email",alice.get("email"),"password","wrong-password-value")).statusCode()==401,"Login failure");
            check(call("bookmarks",null,null).statusCode()==401,"Anonymous bookmark access denied");
            String payload="{\"kind\":\"place\",\"name\":\"Eiffel Tower\",\"city\":\"Paris\",\"country\":\"France\"}";
            check(call("bookmarks",a,Map.of("key","paris-eiffel","payload",payload)).statusCode()==200,"Save own bookmark");
            check(call("bookmarks",a,null).body().contains("Eiffel Tower"),"Own bookmark readable");
            check(call("bookmarks",b,null).body().equals("[]"),"Another user cannot read it");
            check(call("bookmarks",b,Map.of("key","paris-eiffel","action","remove")).statusCode()==200,"Owner-scoped removal");
            check(call("bookmarks",a,null).body().contains("Eiffel Tower"),"Another user cannot remove it");
            check(call("bookmarks",a,Map.of("key","huge","payload","x".repeat(25000))).statusCode()==413,"Bound request size");
            check(call("logout",a,Map.of()).statusCode()==200,"Logout succeeds");
            check(call("bookmarks",a,null).statusCode()==401,"Logged-out token revoked");
            a=token(call("login",null,alice));
            check(call("bookmarks",a,null).body().contains("Eiffel Tower"),"Bookmarks survive sign-in again");
            byte[] expired=new byte[32];Arrays.fill(expired,(byte)3);String old=Base64.getUrlEncoder().withoutPadding().encodeToString(expired);
            store.session(AccountApi.digest(old),store.find(alice.get("email")).id(),System.currentTimeMillis()-1000);
            check(call("bookmarks",old,null).statusCode()==401,"Expired token rejected");
            check(call("delete",a,Map.of("password","wrong-password-value")).statusCode()==403,"Deletion requires password");
            check(call("delete",a,Map.of("password",password)).statusCode()==200,"Delete account");
            check(store.find(alice.get("email"))==null,"Account removed");
            check(call("bookmarks",a,null).statusCode()==401,"Deletion revokes sessions");
            check(call("bookmarks",b,null).statusCode()==200,"Other account unaffected");
            try(var c=DriverManager.getConnection(db);var s=c.createStatement();var r=s.executeQuery("SELECT COUNT(*) FROM app_bookmarks")){r.next();check(r.getInt(1)==0,"Account bookmarks deleted");}
            System.out.println("PASS: hashed passwords, salt uniqueness, login failure, private bookmarks, owner-scoped deletion, request limits, logout, expiry, persistent bookmarks and account deletion.");
        }finally{server.stop(0);executor.shutdownNow();}
    }
}
