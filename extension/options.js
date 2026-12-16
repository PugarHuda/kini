const net = document.getElementById('net')
chrome.storage.sync.get({ net: 'main' }).then(v => { net.value = v.net })
net.onchange = () => chrome.storage.sync.set({ net: net.value })
