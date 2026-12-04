import org.forgerock.http.routing.UriRouterContext

def router = context.asContext(UriRouterContext.class)
def uri = router.originalUri

// OpenIG uses the original URI for both the provider redirect and the callback match.
if (uri.host != null && ((uri.scheme == 'http' && uri.port == 80) || (uri.scheme == 'https' && uri.port == 443))) {
    def query = uri.rawQuery == null ? '' : '?' + uri.rawQuery
    def publicUri = URI.create("${uri.scheme}://${uri.host}${uri.rawPath}${query}".toString())
    def normalizedContext = UriRouterContext.uriRouterContext(context)
        .matchedUri('')
        .remainingUri(router.remainingUri)
        .templateVariables(router.uriTemplateVariables)
        .originalUri(publicUri)
        .build()
    return next.handle(normalizedContext, request)
}

return next.handle(context, request)
