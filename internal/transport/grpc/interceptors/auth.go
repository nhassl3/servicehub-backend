package interceptors

import (
	"context"
	"slices"
	"strings"

	"github.com/nhassl3/servicehub-backend/pkg/auth"
	authv1 "github.com/nhassl3/servicehub-contracts/pkg/pb/auth/v1"
	categoryv1 "github.com/nhassl3/servicehub-contracts/pkg/pb/category/v1"
	notificationv1 "github.com/nhassl3/servicehub-contracts/pkg/pb/notification/v1"
	productv1 "github.com/nhassl3/servicehub-contracts/pkg/pb/product/v1"
	reviewv1 "github.com/nhassl3/servicehub-contracts/pkg/pb/review/v1"
	sellerv1 "github.com/nhassl3/servicehub-contracts/pkg/pb/seller/v1"
	userv1 "github.com/nhassl3/servicehub-contracts/pkg/pb/user/v1"
	"google.golang.org/grpc"
	"google.golang.org/grpc/codes"
	"google.golang.org/grpc/metadata"
	"google.golang.org/grpc/status"
)

type contextKey string

const PayloadKey contextKey = "auth_payload"
const GuestKey contextKey = "auth_guest"

// publicMethods lists gRPC methods that do not require authentication.
var publicMethods = []string{
	authv1.AuthService_Login_FullMethodName,
	authv1.AuthService_Register_FullMethodName,
	userv1.UserService_RequestResetPassword_FullMethodName,
	userv1.UserService_ResetPassword_FullMethodName,
	authv1.AuthService_RefreshToken_FullMethodName,
	categoryv1.CategoryService_ListCategories_FullMethodName,
	productv1.ProductService_ListProducts_FullMethodName,
	productv1.ProductService_GetProduct_FullMethodName,
	productv1.ProductService_SearchProducts_FullMethodName,
	sellerv1.SellerService_GetSellerProfile_FullMethodName,
	reviewv1.ReviewService_ListReviews_FullMethodName,
	notificationv1.NotificationService_ApproveCode_FullMethodName,
	authv1.AuthService_OAuthLogin_FullMethodName,
}

var guestMethods = []string{
	userv1.UserService_RequestVerifyEmail_FullMethodName,
	userv1.UserService_VerifyEmail_FullMethodName,
	userv1.UserService_RequestResetEmail_FullMethodName,
	userv1.UserService_ResetEmail_FullMethodName,
}

// AuthInterceptor returns a gRPC unary interceptor for PASETO token verification.
func AuthInterceptor(tokenManager auth.TokenManager) grpc.UnaryServerInterceptor {
	return func(ctx context.Context, req any, info *grpc.UnaryServerInfo, handler grpc.UnaryHandler) (any, error) {
		if slices.Contains(publicMethods, info.FullMethod) {
			return handler(ctx, req)
		}

		md, ok := metadata.FromIncomingContext(ctx)
		if !ok {
			return nil, status.Error(codes.Unauthenticated, "missing metadata")
		}

		values := md.Get("authorization")
		if len(values) == 0 {
			return nil, status.Error(codes.Unauthenticated, "missing authorization header")
		}

		authHeader := values[0]
		if !strings.HasPrefix(authHeader, "Bearer ") {
			return nil, status.Error(codes.Unauthenticated, "invalid authorization format")
		}
		token := strings.TrimPrefix(authHeader, "Bearer ")

		payload, err := tokenManager.VerifyToken(token)
		if err != nil {
			if auth.IsAny(err) {
				return nil, status.Error(codes.Unauthenticated, err.Error())
			}
			return nil, status.Error(codes.Unauthenticated, "invalid or expired token")
		}

		ctx = context.WithValue(ctx, GuestKey, payload.Username)

		if payload.IsActive == false {
			if slices.Contains(guestMethods, info.FullMethod) {
				return handler(ctx, req)
			}
			return nil, status.Error(codes.PermissionDenied, "email not verified")
		}

		ctx = context.WithValue(ctx, PayloadKey, payload)

		return handler(ctx, req)
	}
}

// GuestFromContext extracts the username from context
func GuestFromContext(ctx context.Context) (string, bool) {
	username, ok := ctx.Value(GuestKey).(string)
	return username, ok
}

// PayloadFromContext extracts the auth payload from context.
func PayloadFromContext(ctx context.Context) (*auth.Payload, bool) {
	payload, ok := ctx.Value(PayloadKey).(*auth.Payload)
	return payload, ok
}
