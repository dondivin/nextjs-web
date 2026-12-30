'use client'
import { createContext, useContext } from 'react'

/*
 * The public website's address (SITE_URL), for links from the back office to site pages.
 * The back office runs on the API server, which may have its own address (api.<domain>): a bare "/en/chat" would open the
 * API's address, not the site. Given by the back-office layout (server) to every page through AppShell.
 */
const SiteUrl = createContext('')
export const SiteUrlProvider = SiteUrl.Provider
export const useSiteUrl = () => useContext(SiteUrl)
