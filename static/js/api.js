

const BASE_URL = "";

function saveToken(token) {
    localStorage.setItem("access_token", token);
}

function getToken() {
    return localStorage.getItem("access_token");
}

function removeToken() {
    localStorage.removeItem("access_token");
}

function isLoggedIn() {
    return getToken() !== null;
}

function getHeaders() {
    const headers = {
        "Content-Type": "application/json",
    };

    const token = getToken();
    if (token) {
        headers["Authorization"] = `Bearer ${token}`;
    }

    return headers;
}

async function apiGet(path) {
    try {
        const response = await fetch(`${BASE_URL}${path}`, {
            method : "GET",
            headers: getHeaders(),
        });

        if (!response.ok) {
            const error = await response.json();
            throw new Error(error.detail || `오류: ${response.status}`);
        }

        return await response.json();

    } catch (error) {
        console.error(`GET ${path} 실패:`, error.message);
        throw error;
    }
}

async function apiPost(path, body) {
    try {
        const response = await fetch(`${BASE_URL}${path}`, {
            method : "POST",
            headers: getHeaders(),
            body   : JSON.stringify(body),
        });

        if (!response.ok) {
            const error = await response.json();
            throw new Error(error.detail || `오류: ${response.status}`);
        }

        const text = await response.text();
        return text ? JSON.parse(text) : null;

    } catch (error) {
        console.error(`POST ${path} 실패:`, error.message);
        throw error;
    }
}

async function apiPatch(path, body) {
    try {
        const response = await fetch(`${BASE_URL}${path}`, {
            method : "PATCH",
            headers: getHeaders(),
            body   : JSON.stringify(body),
        });

        if (!response.ok) {
            const error = await response.json();
            throw new Error(error.detail || `오류: ${response.status}`);
        }

        return await response.json();

    } catch (error) {
        console.error(`PATCH ${path} 실패:`, error.message);
        throw error;
    }
}

async function apiDelete(path) {
    try {
        const response = await fetch(`${BASE_URL}${path}`, {
            method : "DELETE",
            headers: getHeaders(),
        });

        if (!response.ok) {
            const error = await response.json();
            throw new Error(error.detail || `오류: ${response.status}`);
        }

        return true;

    } catch (error) {
        console.error(`DELETE ${path} 실패:`, error.message);
        throw error;
    }
}

function getPayload() {
    const token = getToken();
    if (!token) return null;
    try {
        let base64 = token.split(".")[1].replace(/-/g, "+").replace(/_/g, "/");
        while (base64.length % 4) base64 += "=";
        const json = decodeURIComponent(
            atob(base64).split("").map(
                c => "%" + c.charCodeAt(0).toString(16).padStart(2, "0")
            ).join("")
        );
        return JSON.parse(json);
    } catch {
        return null;
    }
}

function getUserRole() {
    const payload = getPayload();
    return payload ? payload.role : null;
}

function isAdmin() {
    return getUserRole() === "admin";
}

function getUserName() {
    return localStorage.getItem("user_name") || "사용자";
}

function showToast(message, type = "success") {
    const existing = document.getElementById("liveToast");
    if (existing) existing.remove();

    const toastHtml = `
        <div id="liveToast"
             class="toast align-items-center text-bg-${type} border-0"
             role="alert"
             style="position:fixed; bottom:1rem; right:1rem; z-index:9999;">
             <!-- position:fixed: 스크롤해도 항상 같은 위치에 표시 -->
             <!-- z-index:9999: Modal(1055)보다 위에 표시 -->
            <div class="d-flex">
                <div class="toast-body fw-bold">${message}</div>
                <button type="button"
                        class="btn-close btn-close-white me-2 m-auto"
                        data-bs-dismiss="toast"
                        aria-label="닫기">
                </button>
            </div>
        </div>
    `;
    document.body.insertAdjacentHTML("beforeend", toastHtml);

    const toastEl = document.getElementById("liveToast");
    const toast   = new bootstrap.Toast(toastEl, { delay: 3000 });
    toast.show();
}
