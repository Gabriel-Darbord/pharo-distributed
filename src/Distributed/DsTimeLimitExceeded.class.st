"
I say that a task ran longer than its limit and was ended, or that who asked for its value did not want to wait longer.

	(pool submit: [ 1 hour wait ]) valueWithin: 2 seconds
"
Class {
	#name : 'DsTimeLimitExceeded',
	#superclass : 'DsError',
	#category : 'Distributed-Errors',
	#package : 'Distributed',
	#tag : 'Errors'
}
