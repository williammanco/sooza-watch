//
//  AuthManager.swift
//  SoozaWatch
//
//  Authentication manager using Sooza-web REST API
//

import Foundation

enum AuthState: Equatable {
    case loading
    case authenticated(memberId: String, memberName: String)
    case unauthenticated
    case error(String)
}

@MainActor
final class AuthManager: ObservableObject {
    static let shared = AuthManager()
    
    @Published private(set) var authState: AuthState = .loading
    @Published private(set) var authToken: String?
    @Published private(set) var memberId: String?
    @Published private(set) var memberName: String?
    
    // UserDefaults keys for persistence
    private let tokenKey = "sooza_auth_token"
    private let memberIdKey = "sooza_member_id"
    private let memberNameKey = "sooza_member_name"
    
    private init() {
        // Try to restore session from UserDefaults
        restoreSession()
    }
    
    // MARK: - Session Persistence
    
    private func restoreSession() {
        if let token = UserDefaults.standard.string(forKey: tokenKey),
           let memberId = UserDefaults.standard.string(forKey: memberIdKey),
           let memberName = UserDefaults.standard.string(forKey: memberNameKey) {
            self.authToken = token
            self.memberId = memberId
            self.memberName = memberName
            self.authState = .authenticated(memberId: memberId, memberName: memberName)
            print("[Auth] Session restored for: \(memberName)")
        } else {
            self.authState = .unauthenticated
            print("[Auth] No stored session found")
        }
    }
    
    private func saveSession(token: String, memberId: String, memberName: String) {
        UserDefaults.standard.set(token, forKey: tokenKey)
        UserDefaults.standard.set(memberId, forKey: memberIdKey)
        UserDefaults.standard.set(memberName, forKey: memberNameKey)
    }
    
    private func clearSession() {
        UserDefaults.standard.removeObject(forKey: tokenKey)
        UserDefaults.standard.removeObject(forKey: memberIdKey)
        UserDefaults.standard.removeObject(forKey: memberNameKey)
    }
    
    // MARK: - Login with Member ID
    
    func login(memberId: String) async {
        authState = .loading
        
        do {
            let response = try await APIClient.shared.authenticate(memberId: memberId)
            
            self.authToken = response.token
            self.memberId = response.member.id
            self.memberName = response.member.name
            self.authState = .authenticated(memberId: response.member.id, memberName: response.member.name)
            
            // Persist session
            saveSession(token: response.token, memberId: response.member.id, memberName: response.member.name)
            
            print("[Auth] Login successful for: \(response.member.name)")
        } catch let error as APIError {
            self.authState = .error(error.localizedDescription)
            print("[Auth] Login failed: \(error.localizedDescription)")
        } catch {
            self.authState = .error("Connection error. Please try again.")
            print("[Auth] Login failed: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Logout
    
    func logout() {
        authToken = nil
        memberId = nil
        memberName = nil
        authState = .unauthenticated
        clearSession()
        print("[Auth] Logged out")
    }
    
    // MARK: - Token Access
    
    func getAuthToken() -> String? {
        authToken
    }
    
    var isAuthenticated: Bool {
        if case .authenticated = authState {
            return true
        }
        return false
    }
    
    // MARK: - Session Expiration Handling
    
    /// Called when API returns 401 (unauthorized) - token has expired
    func handleSessionExpired() {
        print("[Auth] Session expired - clearing credentials")
        authToken = nil
        memberId = nil
        memberName = nil
        authState = .unauthenticated
        clearSession()
    }
    
    /// Try to refresh the session by re-authenticating with stored member ID
    func refreshSession() async -> Bool {
        guard let storedMemberId = UserDefaults.standard.string(forKey: memberIdKey) else {
            print("[Auth] No stored member ID for refresh")
            handleSessionExpired()
            return false
        }
        
        print("[Auth] Attempting to refresh session for member: \(storedMemberId)")
        
        do {
            let response = try await APIClient.shared.authenticate(memberId: storedMemberId)
            
            self.authToken = response.token
            self.memberId = response.member.id
            self.memberName = response.member.name
            self.authState = .authenticated(memberId: response.member.id, memberName: response.member.name)
            
            // Persist new session
            saveSession(token: response.token, memberId: response.member.id, memberName: response.member.name)
            
            print("[Auth] Session refreshed successfully")
            return true
        } catch {
            print("[Auth] Session refresh failed: \(error.localizedDescription)")
            handleSessionExpired()
            return false
        }
    }
}
