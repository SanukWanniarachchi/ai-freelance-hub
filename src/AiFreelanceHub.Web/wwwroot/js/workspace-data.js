export function createWorkspaceData({ endpoint, origin, token }, fetcher = fetch) {
    const url = new URL(endpoint, origin);
    if (url.origin !== origin || !token || url.username || url.password) {
        throw new Error("The workspace connection is not configured correctly.");
    }

    async function request(method, body) {
        const response = await fetcher(url.href, {
            method,
            credentials: "same-origin",
            redirect: "error",
            cache: "no-store",
            headers: {
                Accept: "application/json",
                ...(body && { "Content-Type": "application/json", RequestVerificationToken: token })
            },
            body
        });

        if (response.status === 401 || response.status === 403) {
            throw new Error("Please sign in with an account that can access this workspace.");
        }
        if (!response.ok) throw new Error("The profile workspace could not complete the request.");
        return response;
    }

    function matchesProfile(profile, fields) {
        return profile === null || (profile && fields.every((field) => typeof profile[field] === "string"));
    }

    function matchesCatalog(catalog, selections) {
        if (!Array.isArray(catalog) || !Array.isArray(selections)) return false;
        if (!catalog.every((item) => Number.isInteger(item?.id) && item.id > 0 && typeof item.name === "string")) {
            return false;
        }
        const ids = new Set(catalog.map(({ id }) => id));
        return ids.size === catalog.length && selections.every((id) => ids.has(id));
    }

    return {
        async load() {
            const response = await request("GET");
            const data = await response.json();
            if (!data ||
                !matchesProfile(data.freelancer, ["name", "title", "location", "bio"]) ||
                !matchesProfile(data.client, ["organization", "location", "about"]) ||
                !matchesCatalog(data.skillCatalog, data.skillIds) ||
                !matchesCatalog(data.serviceCatalog, data.serviceIds)) {
                throw new Error("The profile workspace returned incomplete data.");
            }
            return data;
        },
        async save(section, value) {
            const response = await request("POST", JSON.stringify({ section, value }));
            if (response.status !== 204) throw new Error("The server did not confirm the save.");
            return true;
        }
    };
}
