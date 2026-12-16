const net = document.getElementById('net')
chrome.storage.sync.get({ net: 'onyx' }).then(v => { net.value = v.net })
net.onchange = () => chrome.storage.sync.set({ net: net.value })
