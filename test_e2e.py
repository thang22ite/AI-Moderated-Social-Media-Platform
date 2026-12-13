#!/usr/bin/env python3
"""
=============================================================================
END-TO-END AUTOMATED TEST SUITE FOR INSTAGRAM CLONE MICROSERVICES
Project: DoAnTotNghiep
Usage:
    python test_e2e.py
Requirements:
    System running via Docker: docker compose up -d
=============================================================================
"""

import sys
import json
import urllib.request
import urllib.error
import time

GATEWAY_URL = "http://localhost:8000"

GREEN = "\033[92m"
RED = "\033[91m"
YELLOW = "\033[93m"
BLUE = "\033[94m"
RESET = "\033[0m"

def print_test(name, passed, details=""):
    mark = f"{GREEN}✔ PASS{RESET}" if passed else f"{RED}✖ FAIL{RESET}"
    print(f"[{mark}] {name}")
    if details:
        print(f"       -> {details}")

def request_json(method, path, data=None, token=None):
    url = f"{GATEWAY_URL}{path}"
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    
    body = json.dumps(data).encode("utf-8") if data else None
    req = urllib.request.Request(url, data=body, headers=headers, method=method)
    
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            resp_body = resp.read().decode("utf-8")
            return resp.status, json.loads(resp_body) if resp_body else {}
    except urllib.error.HTTPError as e:
        resp_body = e.read().decode("utf-8")
        try:
            return e.code, json.loads(resp_body)
        except Exception:
            return e.code, {"error": resp_body}
    except Exception as e:
        return 0, {"error": str(e)}

def main():
    print(f"\n{BLUE}==================================================================={RESET}")
    print(f"{BLUE}🚀 RUNNING END-TO-END VERIFICATION ON API GATEWAY (:8000){RESET}")
    print(f"{BLUE}==================================================================={RESET}\n")

    # 1. Health Check
    status, res = request_json("GET", "/health")
    passed = status == 200 and res.get("status") == "healthy"
    print_test("1. Gateway Health Check (/health)", passed, f"Status: {status}, Response: {res}")
    if not passed:
        print(f"\n{RED}❌ API Gateway is not reachable at {GATEWAY_URL}. Please ensure Docker containers are running.{RESET}")
        print("Run: docker compose up -d\n")
        return

    # 2. Register User 1
    timestamp = int(time.time())
    email1 = f"user_{timestamp}@example.com"
    reg1_payload = {
        "email": email1,
        "password": "Password123!",
        "username": f"user_{timestamp}",
        "full_name": "Test User Alpha"
    }
    status, res = request_json("POST", "/api/v1/auth/register", reg1_payload)
    token1 = res.get("data", {}).get("access_token")
    ref_token1 = res.get("data", {}).get("refresh_token")
    user1_id = res.get("data", {}).get("user", {}).get("id")
    passed = status == 200 and bool(token1)
    print_test("2. User Registration (Identity Service)", passed, f"UserID: {user1_id}")

    # 2b. Get Current User Profile (/users/me)
    status, res = request_json("GET", "/api/v1/users/me", token=token1)
    passed = status == 200 and res.get("data", {}).get("profile", {}).get("id") == user1_id
    print_test("2b. Get My Profile (/users/me)", passed, f"Me Username: {res.get('data', {}).get('profile', {}).get('username')}")

    # 3. Register User 2 (for follow & chat testing)
    email2 = f"friend_{timestamp}@example.com"
    reg2_payload = {
        "email": email2,
        "password": "Password123!",
        "username": f"friend_{timestamp}",
        "full_name": "Test Friend Beta"
    }
    status, res = request_json("POST", "/api/v1/auth/register", reg2_payload)
    token2 = res.get("data", {}).get("access_token")
    user2_id = res.get("data", {}).get("user", {}).get("id")
    passed = status == 200 and bool(token2)
    print_test("3. Register Second User (Identity Service)", passed, f"UserID: {user2_id}")

    # 4. User 1 Follows User 2
    status, res = request_json("POST", f"/api/v1/users/{user2_id}/follow", token=token1)
    passed = status == 200 and res.get("data", {}).get("is_following") is True
    print_test("4. Follow User Toggle (Identity Service)", passed, f"Following: {res.get('data')}")

    # 5. Search Users
    status, res = request_json("GET", f"/api/v1/users/search?q=friend_{timestamp}", token=token1)
    passed = status == 200 and res.get("data", {}).get("count", 0) >= 1
    print_test("5. Search Users API (Identity Service)", passed, f"Found: {res.get('data', {}).get('count')} users")

    # 6. Create Post
    post_payload = {
        "caption": "Exploring Vietnam with Microservices! #travel #golang",
        "media": "/media/sample_post.jpg"
    }
    status, res = request_json("POST", "/api/v1/posts", post_payload, token=token1)
    post_id = res.get("data", {}).get("id")
    passed = status == 200 and bool(post_id)
    print_test("6. Create New Post (Post Service)", passed, f"Post ID: {post_id}")

    # 7. List Feed Posts
    status, res = request_json("GET", "/api/v1/posts/feed", token=token1)
    passed = status == 200 and res.get("data", {}).get("count", 0) >= 1
    print_test("7. Get Feed Posts (Post Service)", passed, f"Feed Count: {res.get('data', {}).get('count')}")

    # 8. User 2 Likes User 1's Post
    status, res = request_json("POST", f"/api/v1/posts/{post_id}/like", token=token2)
    passed = status == 200 and res.get("data", {}).get("is_liked") is True
    print_test("8. Like Post Toggle (Post Service)", passed, f"Is Liked: {res.get('data')}")

    # 8b. List Post Likers (Verify full user profiles returned)
    status, res = request_json("GET", f"/api/v1/posts/{post_id}/likes", token=token1)
    likers = res.get("data", {}).get("items", [])
    has_profile = len(likers) > 0 and "username" in likers[0]
    passed = status == 200 and has_profile
    print_test("8b. Get Post Likers With Profile Info", passed, f"Likers: {likers}")

    # 8c. Save Post & Verify Saved Posts Endpoint (/posts/saved)
    status, res = request_json("POST", f"/api/v1/posts/{post_id}/save", token=token1)
    status_saved, res_saved = request_json("GET", "/api/v1/posts/saved", token=token1)
    passed = status == 200 and status_saved == 200 and res_saved.get("data", {}).get("count", 0) >= 1
    print_test("8c. Save Post & List Saved Posts (/posts/saved)", passed, f"Saved Count: {res_saved.get('data', {}).get('count')}")

    # 9. Create Normal Comment (Clean Content -> Approved by AI)
    clean_comment = {"content": "Bức ảnh đẹp tuyệt vời, chúc mừng bạn!"}
    status, res = request_json("POST", f"/api/v1/posts/{post_id}/comments", clean_comment, token=token2)
    clean_comment_id = res.get("data", {}).get("id")
    passed = status == 200 and bool(clean_comment_id)
    print_test("9. Post Safe Comment (AI Moderation -> Approved)", passed, f"Comment ID: {clean_comment_id}")

    # 10. Create Toxic Comment (AI Real-time Block Detection)
    toxic_comment = {"content": "đồ ngu ngốc cút đi chết đi biến thái"}
    status, res = request_json("POST", f"/api/v1/posts/{post_id}/comments", toxic_comment, token=token2)
    # Status should be 400 with code 50002 (ErrCommentBlockedByAI)
    code = res.get("code")
    passed = status == 400 and code == 50002
    print_test("10. Post Toxic Comment (AI Moderation -> BLOCKED)", passed, f"Status: {status}, Code: {code}, Message: {res.get('message')}")

    # 11. Create Story (24h ephemeral)
    story_payload = {
        "content_type": "image",
        "content_url": "/media/story_test.jpg",
        "duration": 5
    }
    status, res = request_json("POST", "/api/v1/stories", story_payload, token=token1)
    story_id = res.get("data", {}).get("id")
    passed = status == 200 and bool(story_id)
    print_test("11. Create Story 24h (Post Service)", passed, f"Story ID: {story_id}")

    # 12. Create Direct Chat Conversation
    chat_payload = {
        "type": "direct",
        "name": "",
        "participant_ids": [user1_id, user2_id]
    }
    status, res = request_json("POST", "/api/v1/chats/conversations", chat_payload, token=token1)
    conv_id = res.get("data", {}).get("id")
    passed = status == 200 and bool(conv_id)
    print_test("12. Create Conversation (Chat Service)", passed, f"Conv ID: {conv_id}")

    # 12b. Verify Direct Conversation Deduplication (Re-use existing 1-1 convo)
    status, res2 = request_json("POST", "/api/v1/chats/conversations", chat_payload, token=token2)
    conv_id_2 = res2.get("data", {}).get("id")
    passed = status == 200 and conv_id_2 == conv_id
    print_test("12b. Direct Conversation Deduplication", passed, f"Returned Existing Conv ID: {conv_id_2}")

    # 13. Send Chat Message
    msg_payload = {"content": "Xin chào! Đây là tin nhắn thử nghiệm từ User 1."}
    status, res = request_json("POST", f"/api/v1/chats/conversations/{conv_id}/messages", msg_payload, token=token1)
    msg_id = res.get("data", {}).get("id")
    passed = status == 200 and bool(msg_id)
    print_test("13. Send Chat Message (Chat Service)", passed, f"Message ID: {msg_id}")

    # 13b. Verify Chat History Message Mapping
    status, res = request_json("GET", f"/api/v1/chats/conversations/{conv_id}/messages", token=token1)
    raw_data = res.get("data")
    msgs = raw_data if isinstance(raw_data, list) else (raw_data or {}).get("items", [])
    has_valid_msg = len(msgs) > 0 and bool(msgs[0].get("from_id")) and bool(msgs[0].get("message"))
    passed = status == 200 and has_valid_msg
    print_test("13b. Verify Loaded Chat Messages (from_id & message fields)", passed, f"Message: {msgs[0].get('message') if msgs else 'N/A'}")

    # 14. User Report
    report_payload = {
        "target_type": "post",
        "target_id": post_id,
        "reason": "Spam quảng cáo",
        "description": "Nội dung có dấu hiệu spam"
    }
    status, res = request_json("POST", "/api/v1/reports", report_payload, token=token2)
    report_id = res.get("data", {}).get("id")
    passed = status == 200 and bool(report_id)
    print_test("14. Submit Violation Report (Admin Service)", passed, f"Report ID: {report_id}")

    # 14b. Verify Notifications Engine (User 1 receives notifications from User 2 actions)
    status, res = request_json("GET", "/api/v1/notifications", token=token1)
    notifs = res.get("data", {}).get("items", [])
    unread_count = res.get("data", {}).get("unread_count", 0)
    passed = status == 200 and len(notifs) >= 1
    print_test("14b. Notifications Engine (GET /api/v1/notifications)", passed, f"Total Notifs: {len(notifs)}, Unread: {unread_count}")

    # 14c. Verify Token Refresh Rotation (POST /api/v1/auth/refresh)
    status, res = request_json("POST", "/api/v1/auth/refresh", {"refresh_token": ref_token1})
    new_access_token = res.get("data", {}).get("access_token")
    passed = status == 200 and bool(new_access_token)
    print_test("14c. Token Refresh Rotation (/api/v1/auth/refresh)", passed, f"Status: {status}, New Token generated")

    # 14d. Verify AI Metrics Engine (GET /api/v1/ai/metrics)
    status, res = request_json("GET", "/api/v1/ai/metrics")
    passed = status == 200 and "subset_accuracy" in res
    print_test("14d. Dynamic AI Evaluation Metrics (/api/v1/ai/metrics)", passed, f"Status: {status}, Model: {res.get('model_name')}, Accuracy: {res.get('subset_accuracy')}")

    # 14e. Verify Admin RBAC & Server-side Search (if ADMIN_EMAIL/ADMIN_PASSWORD provided)
    import os
    status_unauth, _ = request_json("GET", f"/api/v1/admin/users?search=user_{timestamp}", token=token1)
    rbac_passed = status_unauth == 403
    admin_email = os.environ.get("ADMIN_EMAIL", "")
    admin_password = os.environ.get("ADMIN_PASSWORD", "")
    if admin_email and admin_password:
        _, adm_login = request_json("POST", "/api/v1/auth/login", {"email": admin_email, "password": admin_password})
        admin_token = adm_login.get("data", {}).get("access_token")
        status, res = request_json("GET", f"/api/v1/admin/users?search=user_{timestamp}", token=admin_token)
        found_users = res.get("data", {}).get("items", [])
        status_rpt, res_rpt = request_json("GET", "/api/v1/admin/reports?search=Spam", token=admin_token)
        found_rpts = res_rpt.get("data", {}).get("items", [])
        passed = rbac_passed and status == 200 and len(found_users) >= 1 and status_rpt == 200 and len(found_rpts) >= 1
        print_test("14e. Admin RBAC & Server-side Search", passed, f"RBAC(403): {rbac_passed}, Found User: {bool(found_users)}, Found Report: {bool(found_rpts)}")
    else:
        print_test("14e. Admin RBAC Protection (Non-admin blocked with 403)", rbac_passed, f"Status: {status_unauth} (set ADMIN_EMAIL/ADMIN_PASSWORD to test admin search)")

    # 14f. Verify Backend Post Share Endpoint (POST /api/v1/posts/:id/share)
    share_payload = {
        "recipient_id": user2_id,
        "message": "Xem bài viết này hay lắm nè!"
    }
    status, res = request_json("POST", f"/api/v1/posts/{post_id}/share", share_payload, token=token1)
    share_convo_id = res.get("data", {}).get("conversation_id")
    share_msg_id = res.get("data", {}).get("message", {}).get("id")
    passed = status == 200 and bool(share_convo_id) and bool(share_msg_id)
    print_test("14f. Post Share API (POST /api/v1/posts/:id/share)", passed, f"Status: {status}, ConvoID: {share_convo_id}, MsgID: {share_msg_id}")

    # 14g. Verify Typing Indicator API (POST /api/v1/chats/conversations/:id/typing)
    status, res = request_json("POST", f"/api/v1/chats/conversations/{conv_id}/typing", {"is_typing": True}, token=token1)
    passed = status == 200 and res.get("data", {}).get("status") == "ok"
    print_test("14g. Realtime Typing Status (POST /api/v1/chats/conversations/:id/typing)", passed, f"Status: {status}")

    # 14h. Verify Group Leader Update & Authorization (PUT /api/v1/chats/conversations/:id/leader)
    group_payload = {"type": "group", "name": "Test Group", "participant_ids": [user1_id, user2_id]}
    _, grp_res = request_json("POST", "/api/v1/chats/conversations", group_payload, token=token1)
    group_conv_id = grp_res.get("data", {}).get("id") or conv_id
    status, res = request_json("PUT", f"/api/v1/chats/conversations/{group_conv_id}/leader", {"leader_id": user2_id}, token=token1)
    passed = status == 200 and res.get("data", {}).get("updated") == True
    print_test("14h. Group Leader Authorization (PUT /api/v1/chats/conversations/:id/leader)", passed, f"Status: {status}, New Leader: {user2_id}")

    print(f"\n{GREEN}==================================================================={RESET}")
    print(f"{GREEN}🎉 ALL CORE MICROSERVICES TESTS COMPLETED!{RESET}")
    print(f"{GREEN}==================================================================={RESET}\n")

if __name__ == "__main__":
    main()
