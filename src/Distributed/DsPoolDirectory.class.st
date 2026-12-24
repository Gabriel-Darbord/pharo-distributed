"
I make the directory where a pool and its workers write, and remove those that nobody uses any more.

	directory := DsPoolDirectory create

Only the user of this image can enter it. Its name has the number of the process that made it: when that process does not run any more, the next pool on this machine removes the directory. That happens only when the image and all its workers were killed at once.
"
Class {
	#name : 'DsPoolDirectory',
	#superclass : 'Object',
	#category : 'Distributed-Pool',
	#package : 'Distributed',
	#tag : 'Pool'
}

{ #category : 'cleaning' }
DsPoolDirectory class >> abandonedIn: aParent [
	"The directories whose process has ended."

	| prefix |
	prefix := self prefix.
	^ aParent directories select: [ :each |
			  (each basename beginsWith: prefix) and: [
					  | number |
					  number := ((each basename allButFirst: prefix size) copyUpTo: $-) asInteger.
					  number isNotNil and: [ (DsSystem current isRunning: number since: each creationTime) not ] ] ]
]

{ #category : 'creating' }
DsPoolDirectory class >> create [

	^ self createIn: FileLocator temp asFileReference
]

{ #category : 'creating' }
DsPoolDirectory class >> createIn: aParent [

	| directory |
	aParent ensureCreateDirectory.
	self removeAbandonedIn: aParent.
	directory := aParent / ('{1}{2}-{3}' format: {
			              self prefix.
			              DsSystem current processId.
			              (DsHandshake randomBytes: 6) hex }).
	directory createDirectory.
	DsSystem current makePrivate: directory.
	^ directory
]

{ #category : 'accessing' }
DsPoolDirectory class >> prefix [
	"With the name of the machine: a directory may be shared by several, and a number of a process says nothing about those of another machine."

	^ 'pharo-distributed-' , (NetNameResolver localHostName copyUpTo: $.) , '-'
]

{ #category : 'cleaning' }
DsPoolDirectory class >> removeAbandonedIn: aParent [

	(self abandonedIn: aParent) do: [ :each |
			[ each ensureDeleteAll ]
				on: Error
				do: [ :error | "It is of another user, who will remove it" ] ]
]
