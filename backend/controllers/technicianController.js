const User = require("../models/User");

exports.submitVerification = async (req, res) => {
  try {
    const userId = req.user.userId;
    const { proofType } = req.body;

    if (!req.files) {
      return res.status(400).json({ message: "No files were uploaded." });
    }

    const files = req.files;

    const getPath = (fieldName) => {
      return files[fieldName] ? files[fieldName][0].path : null;
    };

    const getPaths = (fieldName) => {
      return files[fieldName] ? files[fieldName].map((file) => file.path) : [];
    };

    const updateData = {
      status: "pending_admin_review",
      proofOfLegitimacyType: proofType,

      cnicFrontUrl: getPath("cnicFront"),
      cnicBackUrl: getPath("cnicBack"),
      selfieWithDateUrl: getPath("selfieWithDate"),

      proof_shopStorefrontUrl: getPath("proof_shopStorefront"),
      proof_shopBillUrl: getPath("proof_shopBill"),

      proof_bizCardOrLetterUrl: getPath("proof_bizCardOrLetter"),

      proof_diplomaUrl: getPath("proof_diploma"),

      proof_workMediaUrls: getPaths("proof_workMedia"),
    };

    const user = await User.findByIdAndUpdate(userId, updateData, {
      new: true,
    });

    if (!user) {
      return res.status(404).json({ message: "User not found." });
    }

    res.status(200).json({
      message:
        "Verification documents submitted! Your application is under review.",
      userStatus: user.status,
    });
  } catch (error) {
    console.error("Verification Submission Error:", error);
    res.status(500).json({ message: "Server error during submission." });
  }
};

exports.getVerifiedTechnicians = async (req, res) => {
  try {
    const { search, sort, minRating, minPrice, maxPrice, category } = req.query;
    let query = {
      role: "technician",
      verificationStatus: "Approved",
      isAvailable: true,
    };

    if (search) {
      const regex = new RegExp(search, "i");
      query.$or = [
        { name: regex },
        { "skills.name": regex },
      ];
    }
    
    if (category && category !== 'All') {
       query["skills.name"] = new RegExp(category, "i");
    }


    if (minPrice || maxPrice) {
      query.serviceCharges = {};
      if (minPrice) query.serviceCharges.$gte = Number(minPrice);
      if (maxPrice) query.serviceCharges.$lte = Number(maxPrice);
    }


    if (minRating) {
      query.averageRating = { $gte: Number(minRating) };
    }

    let sortOption = {};
    if (sort === 'newest') sortOption = { createdAt: -1 };
    else if (sort === 'best_rated') sortOption = { averageRating: -1 };
    else if (sort === 'price_low') sortOption = { serviceCharges: 1 };
    else if (sort === 'price_high') sortOption = { serviceCharges: -1 };


    const technicians = await User.find(query)
      .select("-passwordHash -refreshTokens -twoFactorCode")
      .sort(sortOption)
      .lean();

    const Review = require("../models/Review");



    for (let tech of technicians) {
      const count = await Review.countDocuments({ technicianId: tech._id });
      tech.reviewCount = count;
    }

    res.json(technicians);
  } catch (error) {
    console.error("Get Verified Techs Error:", error);
    res.status(500).json({ message: "Failed to fetch technicians." });
  }
};

exports.getPendingTechnicians = async (req, res) => {
  try {
    const technicians = await User.find({
      role: "technician",
      status: "pending_admin_review",
    }).select("-passwordHash");
    res.json(technicians);
  } catch (error) {
    console.error("Get Pending Techs Error:", error);
    res.status(500).json({ message: "Failed to fetch pending technicians." });
  }
};

exports.approveTechnician = async (req, res) => {
  try {
    const { id } = req.params;
    const user = await User.findById(id);

    if (!user) {
      return res.status(404).json({ message: "Technician not found." });
    }

    user.status = "active";
    user.verificationStatus = "Approved";
    await user.save();

    res.json({ message: "Technician approved successfully!", user });
  } catch (error) {
    console.error("Approve Tech Error:", error);
    res.status(500).json({ message: "Failed to approve technician." });
  }
};

exports.rejectTechnician = async (req, res) => {
  try {
    const { id } = req.params;
    const { reason } = req.body;
    const user = await User.findById(id);

    if (!user) {
      return res.status(404).json({ message: "Technician not found." });
    }

    user.status = "rejected";
    user.verificationStatus = "Rejected";
    
    console.log(`Technician ${id} rejected. Reason: ${reason}`);
    
    await user.save();

    res.json({ message: "Technician rejected successfully!", user });
  } catch (error) {
    console.error("Reject Tech Error:", error);
    res.status(500).json({ message: "Failed to reject technician." });
  }
};

exports.updateProfile = async (req, res) => {
  try {
    const userId = req.user.userId;
    const { name, phone, email, experience, serviceCharges, isAvailable, skills, bio } = req.body;

    const user = await User.findById(userId);
    if (!user) {
      return res.status(404).json({ message: "User not found." });
    }

    if (name) user.name = name;
    if (phone) user.phone = phone;
    if (email) user.email = email;
    if (experience) user.experience = experience;
    if (serviceCharges) user.serviceCharges = Number(serviceCharges);
    if (isAvailable !== undefined) user.isAvailable = isAvailable === 'true' || isAvailable === true;
    if (bio !== undefined) user.bio = bio;


    if (skills) {
      try {
        user.skills = typeof skills === 'string' ? JSON.parse(skills) : skills;
      } catch (e) {
        console.error("Skills Parse Error", e);
      }
    }
    
    if (req.body.availableTimeSlots) {
       try {
           user.availableTimeSlots = typeof req.body.availableTimeSlots === 'string' 
                ? JSON.parse(req.body.availableTimeSlots) 
                : req.body.availableTimeSlots;
       } catch (e) {
           console.error("TimeSlots Parse Error", e);
       }
    }


    if (req.files && req.files['profilePicture']) {
      user.selfieWithDateUrl = req.files['profilePicture'][0].path;
    }

    await user.save();

    res.json({ message: "Profile updated successfully!", user });
  } catch (error) {
    console.error("Update Profile Error:", error);
    res.status(500).json({ message: "Failed to update profile." });
  }
};
