class URLFactory {
    constructor() {
        this.urlInput = document.getElementById('urlInput');
        this.processBtn = document.getElementById('processBtn');
        this.urlPackage = document.getElementById('urlPackage');
        this.shortPackage = document.getElementById('shortPackage');
        this.machine = document.getElementById('machine');
        this.result = document.getElementById('result');
        this.urlText = document.getElementById('urlText');
        this.shortText = document.getElementById('shortText');
        this.finalUrl = document.getElementById('finalUrl');
        this.copyBtn = document.getElementById('copyBtn');
        this.infoBtn = document.getElementById('infoBtn');
        this.infoModal = document.getElementById('infoModal');
        this.closeBtn = document.getElementById('closeBtn');
        
        this.init();
    }
    
    init() {
        this.processBtn.addEventListener('click', () => this.processURL());
        this.urlInput.addEventListener('keypress', (e) => {
            if (e.key === 'Enter') this.processURL();
        });
        this.copyBtn.addEventListener('click', () => this.copyToClipboard());
        this.urlInput.addEventListener('input', () => this.clearError());
        
        // Info popup on hover
        this.infoBtn.addEventListener('mouseenter', () => this.infoModal.classList.add('show'));
        this.infoBtn.addEventListener('mouseleave', () => {
            setTimeout(() => {
                if (!this.infoModal.matches(':hover')) {
                    this.infoModal.classList.remove('show');
                }
            }, 100);
        });
        this.infoModal.addEventListener('mouseleave', () => this.infoModal.classList.remove('show'));
        this.closeBtn.addEventListener('click', () => this.infoModal.classList.remove('show'));
    }
    
    async processURL() {
        const url = this.urlInput.value.trim();
        
        if (!this.validateURL(url)) {
            return;
        }
        
        this.processBtn.disabled = true;
        this.result.classList.remove('show');
        
        // Step 1: Move URL to input belt
        this.urlText.textContent = this.truncateURL(url);
        this.urlPackage.classList.add('moveToMachine');
        
        await this.delay(800);
        
        // Step 2: Machine processing
        this.machine.classList.add('processing');
        this.machine.querySelector('.status').textContent = 'PROCESSING';
        this.urlPackage.style.display = 'none';
        
        // API call
        try {
            const shortUrl = await this.callAPI(url);
            
            await this.delay(1300);
            
            // Step 3: Stop machine and output short URL
            this.machine.classList.remove('processing');
            this.machine.querySelector('.status').textContent = 'READY';
            this.shortText.textContent = shortUrl;
            this.shortPackage.style.display = 'block';
            this.shortPackage.classList.add('moveFromMachine');
            
            await this.delay(800);
            
            // Step 4: Show final result
            this.finalUrl.textContent = shortUrl;
            this.result.classList.add('show');
            
        } catch (error) {
            // Show error coming from factory
            await this.delay(400);
            this.machine.classList.remove('processing');
            this.machine.querySelector('.status').textContent = 'ERROR';
            this.machine.style.background = '#ef4444';
            
            await this.delay(300);
            this.showError(error.message || 'Error processing URL. Please try again.');
            
            await this.delay(500);
            this.machine.style.background = '';
            this.machine.querySelector('.status').textContent = 'READY';
            
            console.error(error);
        } finally {
            this.resetFactory();
        }
    }
    
    async callAPI(url) {
        const API_URL = '{{API_GATEWAY_URL}}';
        
        try {
            const response = await fetch(`${API_URL}/create`, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ long_url: url })
            });
            
            const text = await response.text();
            let data;
            
            try {
                data = JSON.parse(text);
            } catch (e) {
                throw new Error('Invalid response from server');
            }
            
            if (response.ok) {
                return data.short_url;
            } else {
                throw new Error(data.error || 'API request failed');
            }
        } catch (error) {
            console.error('API Error:', error);
            throw error;
        }
    }
    
    resetFactory() {
        setTimeout(() => {
            this.machine.classList.remove('processing');
            this.machine.querySelector('.status').textContent = 'READY';
            this.urlPackage.classList.remove('moveToMachine');
            this.shortPackage.classList.remove('moveFromMachine');
            this.urlPackage.style.display = 'block';
            this.shortPackage.style.display = 'block';
            this.processBtn.disabled = false;
            this.urlText.textContent = 'Enter URL...';
            this.shortText.textContent = 'Short URL';
        }, 1000);
    }
    
    validateURL(url) {
        if (!url) return false;
        
        // Check for spaces
        if (/\s/.test(url)) {
            this.showError('URL cannot contain spaces');
            return false;
        }
        
        try {
            const urlObj = new URL(url);
            
            // Must be http or https
            if (urlObj.protocol !== 'http:' && urlObj.protocol !== 'https:') {
                this.showError('URL must start with http:// or https://');
                return false;
            }
            
            // Must have a hostname
            if (!urlObj.hostname) {
                this.showError('Invalid URL format');
                return false;
            }
            
            // Must have a top-level domain (at least one dot)
            if (!urlObj.hostname.includes('.')) {
                this.showError('URL must have a valid domain (e.g., example.com)');
                return false;
            }
            
            // Check for valid TLD (at least 2 characters after last dot)
            const parts = urlObj.hostname.split('.');
            const tld = parts[parts.length - 1];
            if (tld.length < 2) {
                this.showError('URL must have a valid top-level domain');
                return false;
            }
            
            return true;
        } catch {
            this.showError('Invalid URL format. Please enter a valid URL');
            return false;
        }
    }
    
    showError(message) {
        const toast = document.createElement('div');
        toast.className = 'toast-error';
        toast.innerHTML = `
            <i class="fas fa-exclamation-circle"></i>
            <span>${message}</span>
        `;
        
        document.body.appendChild(toast);
        
        setTimeout(() => {
            toast.classList.add('slide-out');
            setTimeout(() => toast.remove(), 300);
        }, 3000);
    }
    
    truncateURL(url) {
        return url.length > 25 ? url.substring(0, 25) + '...' : url;
    }
    
    delay(ms) {
        return new Promise(resolve => setTimeout(resolve, ms));
    }
    
    clearError() {
        // No longer needed for popup errors
    }
    
    copyToClipboard() {
        const urlToCopy = this.finalUrl.textContent.trim();
        if (!urlToCopy) return;
        
        if (navigator.clipboard && navigator.clipboard.writeText) {
            navigator.clipboard.writeText(urlToCopy).then(() => {
                this.showCopySuccess();
            }).catch(() => {
                this.fallbackCopy(urlToCopy);
            });
        } else {
            this.fallbackCopy(urlToCopy);
        }
    }
    
    fallbackCopy(text) {
        const textArea = document.createElement('textarea');
        textArea.value = text;
        textArea.style.position = 'fixed';
        textArea.style.opacity = '0';
        document.body.appendChild(textArea);
        textArea.select();
        
        try {
            document.execCommand('copy');
            this.showCopySuccess();
        } catch (err) {
            console.error('Copy failed:', err);
        }
        
        document.body.removeChild(textArea);
    }
    
    showCopySuccess() {
        const originalIcon = this.copyBtn.innerHTML;
        this.copyBtn.innerHTML = '<i class="fas fa-check"></i>';
        this.copyBtn.style.background = '#10b981';
        
        setTimeout(() => {
            this.copyBtn.innerHTML = originalIcon;
            this.copyBtn.style.background = '';
        }, 2000);
    }
}

// Initialize the factory when DOM is loaded
document.addEventListener('DOMContentLoaded', () => {
    new URLFactory();
});
