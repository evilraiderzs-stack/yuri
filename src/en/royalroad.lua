-- {"id":14446,"ver":"0.1.0","libVer":"1.0.0","author":"OpenAI","dep":[]}

local baseURL = "https://www.royalroad.com"
local fiction = "/fiction/36735/the-perfect-run"
local cover = "https://www.royalroadcdn.com/public/covers-full/36735-the-perfect-run.webp?time=1604749383"

local function shrinkURL(url)
    local path = url:gsub("^https?://www%.royalroad%.com/", "/")
                    :gsub("^https?://royalroad%.com/", "/")
                    :gsub("[?#].*$", "")
    if path:match("^fiction/") then path = "/" .. path end
    assert(path:match("^/fiction/"), "Invalid Royal Road fiction URL")
    return path
end

local function expandURL(url)
    return baseURL .. shrinkURL(url)
end

local function readChapters(doc, path)
    local chapters, seen = {}, {}
    local prefix = path:gsub("/+$", "") .. "/chapter/"

    -- GETDocument reads the server table before the browser paginates it.
    -- The release date links to the same chapter as the title.
    local rows = doc:select("#chapters tr, tr.chapter-row, tr[data-url*='/chapter/']")
    map(rows, function(row)
        local a = row:selectFirst("td a[href*='/chapter/']")
        if not a then return end
        local link = shrinkURL(a:attr("href"))
        local id = link:match("/chapter/(%d+)")
        if not id or seen[id] then return end
        if link:sub(1, #prefix) ~= prefix and not link:match("^/fiction/chapter/") then
            return
        end
        seen[id] = true
        chapters[#chapters + 1] = NovelChapter {
            title = a:text(),
            link = link,
            order = #chapters + 1,
        }
    end)

    assert(#chapters > 0, "Royal Road chapter table missing. Check the fiction page.")
    local label = doc:selectFirst(".portlet-title:has(#toc) .label")
    local expected = label and tonumber((label:text():gsub(",", ""):match("(%d+)%s+Chapters?")))
    if expected and #chapters < expected then
        error("Incomplete Royal Road table. Received " .. #chapters .. " of " .. expected .. " entries.")
    end
    return AsList(chapters)
end

local function parseNovel(url, loadChapters)
    local path = shrinkURL(url)
    local doc = GETDocument(expandURL(path))
    local title = doc:selectFirst(".fic-title h1") or doc:selectFirst("h1")
    assert(title, "Royal Road fiction title missing")
    local author = doc:selectFirst(".fic-title a[href*='/profile/']")
    local description = doc:selectFirst(".description")
    local image = doc:selectFirst("img[data-type=cover], .cover-art-container img")
    local info = NovelInfo {
        title = title:text(),
        authors = author and AsList({author:text()}) or AsList({}),
        description = description and description:text() or "",
        imageURL = image and image:attr("src") or "",
    }
    if loadChapters then
        info:setChapters(readChapters(doc, path))
    end
    return info
end

local function getPassage(url)
    local doc = GETDocument(expandURL(url))
    local body = doc:selectFirst(".chapter-content")
    assert(body, "Royal Road chapter content missing. Check the chapter in a browser.")
    map(body:select("script, style, iframe, .nav-buttons, .nitropay-ad-placeholder, ins.adsbygoogle"), function(node)
        node:remove()
    end)
    map(body:select("p"), function(p)
        p:removeAttr("data-original-margin")
    end)
    local heading = doc:selectFirst(".fic-title h1") or doc:selectFirst("h1")
    if heading and body:selectFirst("p") and not body:selectFirst("h1, h2") then
        local title = heading:text():gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
        body:child(0):before("<h2>" .. title .. "</h2><hr/>")
    end
    return pageOfElem(body)
end

return {
    id = 14446,
    name = "Royal Road",
    baseURL = baseURL,
    imageURL = baseURL .. "/favicon.ico",
    hasSearch = false,
    chapterType = ChapterType.HTML,
    listings = {
        Listing("Novels", false, function()
            return { Novel { title = "The Perfect Run", link = fiction, imageURL = cover } }
        end),
    },
    parseNovel = parseNovel,
    getPassage = getPassage,
    shrinkURL = shrinkURL,
    expandURL = expandURL,
}

