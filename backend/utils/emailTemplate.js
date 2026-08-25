
exports.createPasswordResetTemplate = (name, resetURL) => {
  return `
    <!DOCTYPE html>
    <html lang="en">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <style>
            body {
                font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif;
                margin: 0;
                padding: 0;
                background-color: #f4f4f7;
            }
            .container {
                width: 90%;
                max-width: 600px;
                margin: 20px auto;
                background-color: #ffffff;
                border-radius: 12px;
                box-shadow: 0 4px 15px rgba(0, 0, 0, 0.05);
                overflow: hidden;
            }
            .header {
                background-color: #2c2c2e; /* Dark theme header */
                color: #ffffff;
                padding: 30px;
                text-align: center;
            }
            .header h1 {
                margin: 0;
                font-size: 28px;
            }
            .content {
                padding: 40px;
                color: #333;
                line-height: 1.6;
            }
            .content p {
                margin-bottom: 25px;
            }
            .button-container {
                text-align: center;
                margin: 30px 0;
            }
            .button {
                background-color: #007aff; /* A professional blue */
                color: #ffffff;
                padding: 14px 28px;
                text-decoration: none;
                border-radius: 8px;
                font-weight: 600;
                font-size: 16px;
                display: inline-block;
            }
            .footer {
                padding: 30px;
                background-color: #f9f9f9;
                text-align: center;
                font-size: 12px;
                color: #888;
            }
            .footer p {
                margin: 5px 0 0 0;
            }
        </style>
    </head>
    <body>
        <div class="container">
            <div class="header">
                <h1>Fix Karlo</h1>
            </div>
            <div class="content">
                <p>Hi ${name},</p>
                <p>We received a request to reset the password for your Fix Karlo account. If you made this request, please click the button below to set a new password. This link is only valid for 10 minutes.</p>
                
                <div class="button-container">
                    <a href="${resetURL}" class="button">Reset Your Password</a>
                </div>
                
                <p>If you didn't request a password reset, you can safely ignore this email. Your password will not be changed.</p>
                
                <p>Thanks,<br>The Fix Karlo Team</p>
            </div>
            <div class="footer">
                <p>&copy; ${new Date().getFullYear()} Fix Karlo. All rights reserved.</p>
                <p>Karachi, Pakistan</p>
            </div>
        </div>
    </body>
    </html>
    `;
};